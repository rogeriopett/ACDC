//Atualizacoes:
//2026.12.01 - Criada: API de boleto hibrido (com Pix) do Bradesco, modo Portal Developers, sem o ACBr. Campos do
//             ACBrBoletoW_Bradesco/ACBrBoletoRet_Bradesco (UseCertificateHTTP). Certificado obrigatorio (mTLS); token
//             client_credentials em /auth/server-mtls/v2/token. O modo legado (assinatura JWT) nao foi portado.
//             Registrar, detalhar, baixar no banco e liquidar (consulta de cada boleto marcado). Sem PDF.
//##############################################################################
// Notas para os testes (nada foi testado contra o banco ainda):             //
//  - So o modo Portal Developers (mTLS + /auth/server-mtls/v2/token). O modo //
//    legado do Bradesco (token com assinatura JWT) NAO foi portado: se a     //
//    conta do cliente for desse modo, precisa portar do ACBr.                //
//  - Conta: CON_CLIENTID/CON_CLIENTSECRET, CON_CEDENTEDOC (CNPJ/CPF do       //
//    beneficiario, separado em raiz/filial/controle), agencia e conta        //
//    (cnegocCobr/negociacao = agencia + conta) e o certificado em PEM.       //
//  - Boleto hibrido (com Pix). Nosso numero = os 11 digitos.                 //
//  - Protesto: minimo de 5 dias.                                             //
//  - O codigo de barras do retorno vem em EBCDIC, entao NAO e gravado: fica  //
//    o calculado pelo sistema. Conferir se bate com o do banco.              //
//  - Pago = codStatus 13, 61 ou 62, ou dtPagto preenchida, ou codStatus 51   //
//    com data de baixa (pago via QR Code). Datas vem como DDMMAAAA.          //
//  - Baixa no banco com codigoBaixa 57.                                      //
//  - Sem PDF pela API.                                                       //
//##############################################################################
unit BoletosAPIBradesco;

interface

uses System.SysUtils, System.Classes, System.JSON, DataModFirenet, BoletosAPIBase;

type
  TBradescoAPI = class(TBancoAPI)
  private
    function Token: String;
    function NossoNumeroAPI: String;
    function AgenciaConta(Tamanho: Integer): String;
    function Produto: String;
    procedure DocumentoBeneficiario(out Numero, Filial, Controle: String);
    function MontarBoleto: TJSONObject;
    function Consultar(out Dados: TJSONObject; out Mensagem: String): TJSONValue;
  protected
    function MensagemErro(Status: Integer; const Resposta: String): String; override;
  public
    constructor Create(DM: TDMFirenet; Conta: Integer; Log: TStrings);
    procedure Registrar(Codigo: Integer; Resultados: TJSONArray); override;
    procedure Detalhar(Codigo: Integer; Resultados: TJSONArray); override;
    procedure Cancelar(Codigo: Integer; Resultados: TJSONArray); override;
    procedure Liquidar(Codigo: Integer; Vendedor: Integer; const Apelido: String; Resultados: TJSONArray); override;
  end;

const
  BANCO_BRADESCO=237;

implementation
uses System.Math, System.StrUtils, BoletosComum;

const
  URLBase='https://openapi.bradesco.com.br';  //sandbox: https://openapisandbox.prebanco.com.br
  CaminhoToken='/auth/server-mtls/v2/token';
  CaminhoRegistro='/boleto-hibrido/cobranca-registro/v1/gerarBoleto';
  CaminhoConsulta='/boleto-hibrido/cobranca-consulta-titulo/v1/consultar';
  CaminhoBaixa='/boleto/cobranca-baixa/v1/baixar';

function DataBradesco(D: TDate): String;
begin
  Result:=FormatDateTime('dd"."mm"."yyyy',D);
end;

function DataDoBradesco(const Valor: String): TDate;
//a consulta devolve a data como DDMMAAAA (as vezes sem o zero do dia: 6042026). Zero ou invalida = 0.
var
  S: String;
  D: TDateTime;
begin
  Result:=0;
  S:=SoDigitos(Valor);
  if (S='') or (StrToIntDef(S,0)=0) then Exit;
  while Length(S)<8 do S:='0'+S;
  if TryEncodeDate(StrToIntDef(Copy(S,5,4),0),StrToIntDef(Copy(S,3,2),0),StrToIntDef(Copy(S,1,2),0),D) then
  Result:=D;
end;

function Perc5(V: Extended): String;
//percentual com 5 casas e ponto (PercentualJurosFormatadoBradesco do ACBr).
begin
  Result:=FormatFloat('0.00000',V,TFormatSettings.Invariant);
end;

function DescricaoStatus(Codigo: Integer): String;
begin
  case Codigo of
    1:  Result:='A VENCER / VENCIDO';
    11: Result:='COM BAIXA SOLICITADA';
    13: Result:='PAGO NO DIA';
    51: Result:='BAIXADO POR ACERTO (PAGO VIA QR CODE)';
    53: Result:='BAIXADO POR DECURSO DE PRAZO';
    57: Result:='BAIXADO CONFORME SEU PEDIDO';
    58: Result:='PROTESTADO';
    59: Result:='DEVOLVIDO';
    61: Result:='PAGO';
    62: Result:='PAGO EM CARTORIO';
  else
    Result:='SITUACAO '+Codigo.ToString;
  end;
end;

constructor TBradescoAPI.Create(DM: TDMFirenet; Conta: Integer; Log: TStrings);
begin
  inherited Create(DM,Conta,BANCO_BRADESCO,'Bradesco',True,Log);
  if (Length(FCedenteDoc)<>11) and (Length(FCedenteDoc)<>14) then
  raise Exception.Create('Informe o CPF/CNPJ do cedente (beneficiário) no cadastro da conta do Bradesco.');
  if (FAgencia='') or (FContaCorrente='') then
  raise Exception.Create('Informe a agência e a conta do Bradesco no cadastro da conta.');
  FHeaders.Values['Accept-Encoding']:='identity';
end;

function TBradescoAPI.MensagemErro(Status: Integer; const Resposta: String): String;
//erros do Bradesco: {"details":[{"name","value"}]}, {"code","message"} ou {"codMensagem","mensagem"}.
var
  JSON: TJSONValue;
  Obj: TJSONObject;
  Lista: TJSONArray;
  Item: TJSONValue;
begin
  Result:='';
  JSON:=TJSONObject.ParseJSONValue(Resposta);
  try
    Obj:=JPrimeiro(JSON);
    if Assigned(Obj) then
    begin
      Lista:=JLista(Obj,'details');
      if Assigned(Lista) then
      for Item in Lista do
      if Item is TJSONObject then
      Result:=Trim(Result+' '+JTexto(TJSONObject(Item),'name')+': '+JTexto(TJSONObject(Item),'value')+'.');
      if Result='' then Result:=Trim(JTexto(Obj,'message')+' '+JTexto(Obj,'mensagem'));
    end;
  finally
    JSON.Free;
  end;
  if Result='' then
  Result:=inherited MensagemErro(Status,Resposta) else
  Result:='ERRO '+Status.ToString+' DO BRADESCO. '+Result;
end;

function TBradescoAPI.Token: String;
begin
  Result:=TokenClientCredentials(URLBase+CaminhoToken,'');
end;

function TBradescoAPI.NossoNumeroAPI: String;
//o BOL_NOSSONUMERO do Bradesco (PrepararBoleto) tem o numero (11) + DV. A API usa os 11.
var N: String;
begin
  N:=SoDigitos(FDM.TBBoletosBOL_NOSSONUMERO.Value);
  if Length(N)>=11 then
  Result:=Copy(N,1,11) else
  Result:=FDM.TBBoletosBOL_CODIGO.Value.ToString;
end;

function TBradescoAPI.AgenciaConta(Tamanho: Integer): String;
//agencia + zeros + conta sem zeros a esquerda, no tamanho pedido (AgenciaContaFormatada do ACBr).
var C: String;
begin
  C:=FContaCorrente;
  while (Length(C)>1) and (C[1]='0') do Delete(C,1,1);
  Result:=FAgencia;
  while Length(Result)+Length(C)<Tamanho do Result:=Result+'0';
  Result:=Result+C;
end;

function TBradescoAPI.Produto: String;
//carteira sem zeros a esquerda.
begin
  Result:=IntToStr(FDM.TBBoletosBOL_CARTEIRACOD.Value);
end;

procedure TBradescoAPI.DocumentoBeneficiario(out Numero, Filial, Controle: String);
//CNPJ: raiz (8) + filial (4) + controle (2); CPF: numero (9) + filial 0 + controle (2).
begin
  if Length(FCedenteDoc)=14 then
  begin
    Numero:=Copy(FCedenteDoc,1,8);
    Filial:=Copy(FCedenteDoc,9,4);
    Controle:=Copy(FCedenteDoc,13,2);
  end else
  begin
    Numero:=Copy(FCedenteDoc,1,9);
    Filial:='0';
    Controle:=Copy(FCedenteDoc,10,2);
  end;
end;

function TBradescoAPI.MontarBoleto: TJSONObject;
//corpo do gerarBoleto (RegistraHibrido do ACBrBoletoW_Bradesco no Portal Developers).
var
  Numero, Filial, Controle, Documento, CEP: String;
  Taxa, Multa: Extended;
  Dias, I: Integer;
begin
  DocumentoBeneficiario(Numero,Filial,Controle);
  Result:=TJSONObject.Create;
  Result.AddPair('registrarTitulo',TJSONNumber.Create(1));
  Result.AddPair('codUsuario','APISERVIC');
  Result.AddPair('nroCpfCnpjBenef',Numero);
  Result.AddPair('filCpfCnpjBenef',Filial);
  Result.AddPair('digCpfCnpjBenef',Controle);
  Result.AddPair('tipoAcesso',TJSONNumber.Create(2));
  Result.AddPair('cpssoaJuridContr',TJSONNumber.Create(0));
  Result.AddPair('ctpoContrNegoc',TJSONNumber.Create(0));
  Result.AddPair('nseqContrNegoc',TJSONNumber.Create(0));
  Result.AddPair('cidtfdProdCobr',Produto);
  Result.AddPair('cnegocCobr',AgenciaConta(18));
  Result.AddPair('codigoBanco',TJSONNumber.Create(237));
  Result.AddPair('filler','');
  Result.AddPair('eNseqContrNegoc',TJSONNumber.Create(0));
  Result.AddPair('tipoRegistro',TJSONNumber.Create(1));
  Result.AddPair('cprodtServcOper',TJSONNumber.Create(0));
  Result.AddPair('ctitloCobrCdent',NossoNumeroAPI);
  Result.AddPair('ctitloCliCdent',FDM.TBBoletosBOL_CODIGO.Value.ToString);
  if FDM.TBBoletosBOL_DTCADASTRO.IsNull then
  Result.AddPair('demisTitloCobr',DataBradesco(Date)) else
  Result.AddPair('demisTitloCobr',DataBradesco(FDM.TBBoletosBOL_DTCADASTRO.Value));
  Result.AddPair('dvctoTitloCobr',DataBradesco(FDM.TBBoletosBOL_DTVENCIMENTO.Value));
  Result.AddPair('cidtfdTpoVcto',TJSONNumber.Create(0));
  Result.AddPair('cindcdEconmMoeda','00006');
  Result.AddPair('vnmnalTitloCobr',TJSONNumber.Create(Round(FDM.TBBoletosBOL_VALORTOTAL.AsExtended*100)));
  Result.AddPair('qmoedaNegocTitlo',TJSONNumber.Create(0));
  //especie: 02 = DM, 03 = DMI (as mesmas do Firenet).
  Result.AddPair('cespceTitloCobr',IfThen(Copy(FDM.TBBoletosBOL_ESPECIEDOC.Value,1,2)='03','03','02'));
  Result.AddPair('cindcdAceitSacdo','N');
  Result.AddPair('ctpoPrzDecurs',TJSONNumber.Create(0));
  Result.AddPair('cctrlPartcTitlo',TJSONNumber.Create(0));
  Result.AddPair('cformaEmisPplta','02');
  Result.AddPair('cindcdPgtoParcial','N');
  Result.AddPair('qtdePgtoParcial',TJSONNumber.Create(0));
  Result.AddPair('filler1','');

  //negativacao nao vai (no Firenet tambem nao chegava ao banco).
  Result.AddPair('codNegativacao',TJSONNumber.Create(0));
  Result.AddPair('diasNegativacao',TJSONNumber.Create(0));

  //protesto: 1 = dias corridos, 2 = dias uteis; minimo de 5 dias.
  Dias:=0;
  if ((FDM.TBBoletosBOL_PROTESTOTIPO.Value='PROTESTAR CORRIDO') or (FDM.TBBoletosBOL_PROTESTOTIPO.Value='PROTESTAR UTEIS')) and
     (not FDM.TBBoletosBOL_DTPROTESTO.IsNull) then
  Dias:=Max(Trunc(FDM.TBBoletosBOL_DTPROTESTO.Value-FDM.TBBoletosBOL_DTVENCIMENTO.Value),0);
  if (Dias>0) and (Dias<5) then
  raise Exception.Create('O Bradesco exige no mínimo 5 dias depois do vencimento para o protesto.');
  if Dias>0 then
  begin
    Result.AddPair('ctpoProteTitlo',TJSONNumber.Create(System.Math.IfThen(FDM.TBBoletosBOL_PROTESTOTIPO.Value='PROTESTAR UTEIS',2,1)));
    Result.AddPair('ctpoPrzProte',TJSONNumber.Create(Dias));
    Result.AddPair('ctpoProteDecurs',TJSONNumber.Create(System.Math.IfThen(FDM.TBBoletosBOL_PROTESTOTIPO.Value='PROTESTAR UTEIS',2,1)));
  end else
  begin
    Result.AddPair('ctpoProteTitlo',TJSONNumber.Create(0));
    Result.AddPair('ctpoPrzProte',TJSONNumber.Create(0));
    Result.AddPair('ctpoProteDecurs',TJSONNumber.Create(0));
  end;

  //juros: valor por dia (vdiaJuroMora, em centavos) ou percentual ao mes (ptxJuroVcto). Taxa diaria vira mensal (x30) e valor
  //mensal vira diario (/30). Comeca 1 dia depois do vencimento.
  Taxa:=FDM.TBBoletosBOL_MORAJUROS.AsExtended;
  if (Taxa>0) and ((FDM.TBBoletosBOL_MORATIPO.Value='VALOR DIA') or (FDM.TBBoletosBOL_MORATIPO.Value='VALOR MENSAL')) then
  begin
    if FDM.TBBoletosBOL_MORATIPO.Value='VALOR MENSAL' then Taxa:=Taxa/30;
    Result.AddPair('ptxJuroVcto',TJSONNumber.Create(0));
    Result.AddPair('vdiaJuroMora',TJSONNumber.Create(Round(Taxa*100)));
    Result.AddPair('qdiaInicJuro',TJSONNumber.Create(1));
  end else
  if (Taxa>0) and ((FDM.TBBoletosBOL_MORATIPO.Value='TAXA MENSAL') or (FDM.TBBoletosBOL_MORATIPO.Value='TAXA DIARIA')) then
  begin
    if FDM.TBBoletosBOL_MORATIPO.Value='TAXA DIARIA' then Taxa:=Taxa*30;
    Result.AddPair('ptxJuroVcto',Perc5(Taxa));
    Result.AddPair('vdiaJuroMora',TJSONNumber.Create(0));
    Result.AddPair('qdiaInicJuro',TJSONNumber.Create(1));
  end else
  begin
    Result.AddPair('ptxJuroVcto',TJSONNumber.Create(0));
    Result.AddPair('vdiaJuroMora',TJSONNumber.Create(0));
    Result.AddPair('qdiaInicJuro',TJSONNumber.Create(0));
  end;

  //multa: percentual (pmultaAplicVcto) ou valor (vmultaAtrsoPgto, em centavos), 1 dia depois do vencimento.
  Multa:=FDM.TBBoletosBOL_MULTA.AsExtended;
  if (Multa>0) and (FDM.TBBoletosBOL_MULTATIPO.Value='VALOR FIXO') then
  begin
    Result.AddPair('pmultaAplicVcto',TJSONNumber.Create(0));
    Result.AddPair('vmultaAtrsoPgto',TJSONNumber.Create(Round(Multa*100)));
    Result.AddPair('qdiaInicMulta',TJSONNumber.Create(1));
  end else
  if (Multa>0) and (FDM.TBBoletosBOL_MULTATIPO.Value='PERCENTUAL') then
  begin
    Result.AddPair('pmultaAplicVcto',Perc5(Multa));
    Result.AddPair('vmultaAtrsoPgto',TJSONNumber.Create(0));
    Result.AddPair('qdiaInicMulta',TJSONNumber.Create(1));
  end else
  begin
    Result.AddPair('pmultaAplicVcto',TJSONNumber.Create(0));
    Result.AddPair('vmultaAtrsoPgto',TJSONNumber.Create(0));
    Result.AddPair('qdiaInicMulta',TJSONNumber.Create(0));
  end;

  //desconto nao vai para o banco (como no Firenet).
  for I:=1 to 3 do
  begin
    Result.AddPair('pdescBonifPgto0'+I.ToString,TJSONNumber.Create(0));
    Result.AddPair('vdescBonifPgto0'+I.ToString,TJSONNumber.Create(0));
    Result.AddPair('dlimDescBonif'+I.ToString,'');
  end;
  Result.AddPair('ctpoPrzCobr','00');
  Result.AddPair('pdescBonifPgto','');
  Result.AddPair('vdescBonifPgto','');
  Result.AddPair('dlimBonifPgto','');
  Result.AddPair('vabtmtTitloCobr',TJSONNumber.Create(0));
  Result.AddPair('viofPgtoTitlo',TJSONNumber.Create(0));
  Result.AddPair('filler2','');

  if FDM.TBBoletosBOL_TIPOPESSOA.Value='J' then Documento:=SoDigitos(FDM.TBBoletosBOL_CNPJ.Value) else Documento:=SoDigitos(FDM.TBBoletosBOL_CPF.Value);
  CEP:=SoDigitos(FDM.TBBoletosBOL_CEP.Value);
  Result.AddPair('isacdoTitloCobr',TextoAPI(FDM.TBBoletosBOL_NOME.Value,70));
  Result.AddPair('elogdrSacdoTitlo',TextoAPI(FDM.TBBoletosBOL_ENDERECO.Value,40));
  Result.AddPair('enroLogdrSacdo',TextoAPI(FDM.TBBoletosBOL_NUMERO.Value,10));
  Result.AddPair('ecomplLogdrSacdo',TextoAPI(FDM.TBBoletosBOL_COMPLEMENTO.Value,15));
  Result.AddPair('ccepSacdoTitlo',Copy(CEP,1,5));
  Result.AddPair('ccomplCepSacdo',Copy(CEP,6,3));
  Result.AddPair('ebairoLogdrSacdo',TextoAPI(FDM.TBBoletosBOL_BAIRRO.Value,40));
  Result.AddPair('imunSacdoTitlo',TextoAPI(FDM.TBBoletosBOL_CIDADE.Value,30));
  Result.AddPair('csglUfSacdo',TextoAPI(FDM.TBBoletosBOL_ESTADO.Value,2));
  Result.AddPair('indCpfCnpjSacdo',IfThen(FDM.TBBoletosBOL_TIPOPESSOA.Value='J','2','1'));
  Result.AddPair('nroCpfCnpjSacdo',Documento);
  Result.AddPair('renderEletrSacdo','');
  Result.AddPair('cdddFoneSacdo','');
  Result.AddPair('cfoneSacdoTitlo','');
  Result.AddPair('bancoDeb',TJSONNumber.Create(0));
  Result.AddPair('agenciaDeb',TJSONNumber.Create(0));
  Result.AddPair('agenciaDebDv',TJSONNumber.Create(0));
  Result.AddPair('contaDeb',TJSONNumber.Create(0));
  Result.AddPair('bancoCentProt',TJSONNumber.Create(0));
  Result.AddPair('agenciaDvCentPr',TJSONNumber.Create(0));
  //sacador avalista: nao tem no Firenet (valores padrao do Portal Developers).
  Result.AddPair('isacdrAvalsTitlo','');
  Result.AddPair('nroCpfCnpjSacdr','0');
  Result.AddPair('ccepSacdrTitlo','0');
  Result.AddPair('ccomplCepSacdr','0');
  Result.AddPair('elogdrSacdrAvals','');
  Result.AddPair('enroLogdrSacdr','0');
  Result.AddPair('ecomplLogdrSacdr','');
  Result.AddPair('ebairoLogdrSacdr','');
  Result.AddPair('imunSacdrAvals','');
  Result.AddPair('csglUfSacdr','');
  Result.AddPair('indCpfCnpjSacdr','0');
  Result.AddPair('renderEletrSacdr','');
  Result.AddPair('cdddFoneSacdr','0');
  Result.AddPair('cfoneSacdrTitlo','0');
  Result.AddPair('filler3',TJSONNumber.Create(0));
  Result.AddPair('fase',TJSONNumber.Create(1));
  Result.AddPair('cindcdCobrMisto','S');
  Result.AddPair('ialiasAdsaoCta','');
  Result.AddPair('iconcPgtoSpi','');
  Result.AddPair('caliasAdsaoCta','');
  Result.AddPair('ilinkGeracQrcd','');
  Result.AddPair('wqrcdPdraoMercd','');
  Result.AddPair('validadeAposVencimento','');
  Result.AddPair('filler4','');
  Result.AddPair('idLoc','');
end;

procedure TBradescoAPI.Registrar(Codigo: Integer; Resultados: TJSONArray);
var
  Corpo, Dados: TJSONObject;
  JSON: TJSONValue;
  Resposta: String;
  Status: Integer;
begin
  try
    if not AbrirBoleto(Codigo,Resultados) then Exit;
    if FDM.TBBoletosBOL_STATUS.Value<>'A' then
    begin
      Resultados.AddElement(ResultadoBoleto(FDM,'','APENAS BOLETOS EM ABERTO PODEM SER REGISTRADOS.',0));
      Exit;
    end;
    if Registrado then
    begin
      Resultados.AddElement(ResultadoBoleto(FDM,'','BOLETO JÁ REGISTRADO.',0));
      Exit;
    end;

    Corpo:=MontarBoleto;
    try
      Resposta:=Requisitar('POST',URLBase+CaminhoRegistro,Corpo.ToJSON,Token,Status);
    finally
      Corpo.Free;
    end;
    if (Status<>200) and (Status<>201) then
    begin
      Resultados.AddElement(ResultadoBoleto(FDM,'',MensagemErro(Status,Resposta),0));
      Exit;
    end;

    JSON:=TJSONObject.ParseJSONValue(Resposta);
    try
      Dados:=JPrimeiro(JSON);
      //o codigo de barras vem em EBCDIC (codBarras10): fica o calculado pelo sistema. A linha digitavel vem em linhaDig10.
      GravarRetorno(Codigo,IfThen(JTexto(Dados,'ctitloCobrCdent')<>'',JTexto(Dados,'ctitloCobrCdent'),NossoNumeroAPI),'','',
        JTexto(Dados,'wqrcdPdraoMercd'));
    finally
      JSON.Free;
    end;

    AbrirBoleto(Codigo,Resultados);
    Resultados.AddElement(ResultadoBoleto(FDM,'A VENCER','BOLETO REGISTRADO COM SUCESSO.',0));
  except on ex:Exception do
    Resultados.AddElement(ResultadoAPI(Codigo,0,'','','',UpperCase(ex.Message),0));
  end;
end;

function TBradescoAPI.Consultar(out Dados: TJSONObject; out Mensagem: String): TJSONValue;
//POST consultar (boleto hibrido): contaProduto, CPF/CNPJ do beneficiario, produto e nosso numero. O chamador libera o JSON.
var
  Corpo: TJSONObject;
  Numero, Filial, Controle, Resposta: String;
  Status: Integer;
begin
  Result:=nil;
  Dados:=nil;
  Mensagem:='';
  DocumentoBeneficiario(Numero,Filial,Controle);
  Corpo:=TJSONObject.Create;
  try
    Corpo.AddPair('contaProduto',AgenciaConta(11));
    Corpo.AddPair('controleCpfCnpjUsuario',Controle);
    Corpo.AddPair('cpfCnpjUsuario',Numero);
    Corpo.AddPair('filialCnpjUsuario',Filial);
    Corpo.AddPair('idProduto',Produto);
    Corpo.AddPair('nomePersonalizado','');
    Corpo.AddPair('nossoNumero',NossoNumeroAPI);
    Corpo.AddPair('seqTitulo','0');
    Corpo.AddPair('status',TJSONNumber.Create(0));
    Resposta:=Requisitar('POST',URLBase+CaminhoConsulta,Corpo.ToJSON,Token,Status);
  finally
    Corpo.Free;
  end;
  if Status<>200 then
  begin
    Mensagem:=MensagemErro(Status,Resposta);
    Exit;
  end;
  Result:=TJSONObject.ParseJSONValue(Resposta);
  Dados:=JPrimeiro(Result);
  if not Assigned(Dados) then
  begin
    FreeAndNil(Result);
    Mensagem:='RETORNO INESPERADO DO BRADESCO. VERIFIQUE O RETORNO DO BANCO.';
  end;
end;

procedure TBradescoAPI.Detalhar(Codigo: Integer; Resultados: TJSONArray);
var
  JSON: TJSONValue;
  Dados: TJSONObject;
  Mensagem, Situacao: String;
  Codigo2: Integer;
begin
  try
    if not AbrirBoleto(Codigo,Resultados) then Exit;
    JSON:=Consultar(Dados,Mensagem);
    if not Assigned(JSON) then
    begin
      Resultados.AddElement(ResultadoBoleto(FDM,'',Mensagem,0));
      Exit;
    end;
    try
      Codigo2:=StrToIntDef(JTexto(Dados,'codStatus'),0);
      Situacao:=DescricaoStatus(Codigo2);
      if (FDM.TBBoletosBOL_STATUS.Value='A') and not Registrado then
      GravarRetorno(Codigo,NossoNumeroAPI,'','','');
    finally
      JSON.Free;
    end;
    AbrirBoleto(Codigo,Resultados);
    Mensagem:='BOLETO DETALHADO COM SUCESSO. SITUAÇÃO NO BANCO: '+Situacao+'.';
    if (FDM.TBBoletosBOL_STATUS.Value='A') and ((Codigo2=13) or (Codigo2=61) or (Codigo2=62)) then
    Mensagem:=Mensagem+' USE O CONSULTAR PAGAMENTOS PARA BAIXAR.';
    Resultados.AddElement(ResultadoBoleto(FDM,Situacao,Mensagem,0));
  except on ex:Exception do
    Resultados.AddElement(ResultadoAPI(Codigo,0,'','','',UpperCase(ex.Message),0));
  end;
end;

procedure TBradescoAPI.Cancelar(Codigo: Integer; Resultados: TJSONArray);
//POST baixar com codigoBaixa 57 (conforme pedido do beneficiario). O boleto do sistema continua como esta (como no Firenet).
var
  Corpo, Documento: TJSONObject;
  Numero, Filial, Controle, Resposta: String;
  Status: Integer;
begin
  try
    if not AbrirBoleto(Codigo,Resultados) then Exit;
    if FDM.TBBoletosBOL_STATUS.Value<>'A' then
    begin
      Resultados.AddElement(ResultadoBoleto(FDM,'','APENAS BOLETOS EM ABERTO PODEM SER CANCELADOS.',0));
      Exit;
    end;
    if not Registrado then
    begin
      Resultados.AddElement(ResultadoBoleto(FDM,'','BOLETO AINDA NÃO REGISTRADO.',0));
      Exit;
    end;
    DocumentoBeneficiario(Numero,Filial,Controle);
    Corpo:=TJSONObject.Create;
    try
      Documento:=TJSONObject.Create;
      Documento.AddPair('cpfCnpj',Numero);
      Documento.AddPair('filial',Filial);
      Documento.AddPair('controle',Controle);
      Corpo.AddPair('cpfCnpj',Documento);
      Corpo.AddPair('produto',Produto);
      Corpo.AddPair('negociacao',AgenciaConta(11));
      Corpo.AddPair('nossoNumero',NossoNumeroAPI);
      Corpo.AddPair('sequencia','0');
      Corpo.AddPair('codigoBaixa','57');
      Resposta:=Requisitar('POST',URLBase+CaminhoBaixa,Corpo.ToJSON,Token,Status);
    finally
      Corpo.Free;
    end;
    if (Status>=200) and (Status<300) then
    Resultados.AddElement(ResultadoBoleto(FDM,'BAIXADO','BOLETO BAIXADO NO BANCO. SE FOR O CASO, CANCELE TAMBÉM NO CADASTRO DE BOLETOS.',0)) else
    Resultados.AddElement(ResultadoBoleto(FDM,'',MensagemErro(Status,Resposta),0));
  except on ex:Exception do
    Resultados.AddElement(ResultadoAPI(Codigo,0,'','','',UpperCase(ex.Message),0));
  end;
end;

procedure TBradescoAPI.Liquidar(Codigo: Integer; Vendedor: Integer; const Apelido: String; Resultados: TJSONArray);
//pago = codStatus 13 (pago no dia), 61 (pago), 62 (pago em cartorio), 51 com data de baixa (pago via QR Code) ou data de
//pagamento preenchida. Valor: vlrPagto no status 61; senao valMoeda (centavos).
var
  JSON: TJSONValue;
  Dados: TJSONObject;
  Mensagem, Situacao: String;
  Status: Integer;
  ValorPago: Extended;
  DataPagamento, DataBaixa: TDate;
  Pago: Boolean;
begin
  try
    if not AbrirBoleto(Codigo,Resultados) then Exit;
    if not Registrado then
    begin
      Resultados.AddElement(ResultadoBoleto(FDM,'','BOLETO AINDA NÃO REGISTRADO.',0));
      Exit;
    end;
    JSON:=Consultar(Dados,Mensagem);
    if not Assigned(JSON) then
    begin
      Resultados.AddElement(ResultadoBoleto(FDM,'',Mensagem,0));
      Exit;
    end;
    try
      Status:=StrToIntDef(JTexto(Dados,'codStatus'),0);
      Situacao:=DescricaoStatus(Status);
      DataPagamento:=DataDoBradesco(JTexto(Dados,'dtPagto'));
      DataBaixa:=DataDoBradesco(JTexto(Dados,'dtBaixa'));
      if Status=61 then
      ValorPago:=JNumero(Dados,'vlrPagto') else
      ValorPago:=JNumero(Dados,'valMoeda')/100;
      Pago:=(Status=13) or (Status=61) or (Status=62) or (DataPagamento>0) or ((Status=51) and (DataBaixa>0));
      if not Pago then ValorPago:=0;
      if DataPagamento=0 then DataPagamento:=DataBaixa;
    finally
      JSON.Free;
    end;

    if not Pago then
    begin
      if Status>=51 then
      Resultados.AddElement(ResultadoBoleto(FDM,Situacao,'ESTE BOLETO FOI BAIXADO NO BANCO.',FDM.TBBoletosBOL_VALORPAGO.AsExtended)) else
      Resultados.AddElement(ResultadoBoleto(FDM,Situacao,'ESTE BOLETO AINDA NÃO FOI PAGO. ('+Situacao+')',0));
      Exit;
    end;
    BaixarPago(Codigo,Situacao,DataPagamento,ValorPago,Vendedor,Apelido,Resultados);
  except on ex:Exception do
    Resultados.AddElement(ResultadoAPI(Codigo,0,'','','',UpperCase(ex.Message),0));
  end;
end;

end.
