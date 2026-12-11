//Atualizacoes:
//2026.12.01 - Criada: API de boletos do Itau sem o ACBr, com os campos do ACBrBoletoW_Itau_API/ACBrBoletoRet_Itau_API.
//             Certificado obrigatorio (mTLS); token client_credentials em sts.itau.com.br; x-itau-apikey = Client ID.
//             Com chave Pix na conta, registra pelo Bolecode (recebimentos-pix/boletos-pix); sem chave, pelo cash_management.
//             Registrar, detalhar, baixar no banco e liquidar (consulta de cada boleto marcado). Sem PDF.
//##############################################################################
// Notas para os testes (nada foi testado contra o banco ainda):             //
//  - Conta: CON_CLIENTID/CON_CLIENTSECRET da aplicacao do Itau, agencia (4), //
//    conta (7) e digito: id_beneficiario = agencia + conta + DV.             //
//  - Com chave Pix na conta (CON_CHAVEPIX), registra pelo Bolecode           //
//    (pix-pj.api.itau.com/recebimentos-pix/v1/boletos-pix); sem chave, pelo  //
//    api.gateway.itau.com.br/cash_management/v2/boletos. Testar os dois.     //
//  - A consulta usa outro host (secure.api.cloud.itau.com.br/boletoscash/v2),//
//    como no ACBr, com view=specific; usa o ultimo item de "data".           //
//  - Valores em centavos com zeros a esquerda (17) e percentuais com 5 casas //
//    (12 digitos). Conferir se o banco aceita os limites de tamanho dos      //
//    campos (nome, endereco etc.): podem precisar de corte.                  //
//  - As instrucoes de texto nao viram instrucao de cobranca (o Itau espera   //
//    codigos).                                                               //
//  - Pago = situacao PAGA/PAGO/L/LC/BL/"BAIXA POR TER SIDO LIQUIDADO" ou     //
//    pagamentos_cobranca com valor.                                          //
//  - x-itau-correlationID e um GUID novo a cada chamada.                     //
//  - Sem PDF pela API.                                                       //
//##############################################################################
unit BoletosAPIItau;

interface

uses System.SysUtils, System.Classes, System.JSON, DataModFirenet, BoletosAPIBase;

type
  TItauAPI = class(TBancoAPI)
  private
    function Token: String;
    function IdBeneficiario: String;
    function NossoNumeroAPI: String;
    function Carteira: String;
    function ComPix: Boolean;
    function MontarDadoBoleto: TJSONObject;
    procedure NovoCorrelation;
  public
    constructor Create(DM: TDMFirenet; Conta: Integer; Log: TStrings);
    procedure Registrar(Codigo: Integer; Resultados: TJSONArray); override;
    procedure Detalhar(Codigo: Integer; Resultados: TJSONArray); override;
    procedure Cancelar(Codigo: Integer; Resultados: TJSONArray); override;
    procedure Liquidar(Codigo: Integer; Vendedor: Integer; const Apelido: String; Resultados: TJSONArray); override;
  end;

const
  BANCO_ITAU=341;

implementation
uses System.Math, System.StrUtils, System.DateUtils, BoletosComum;

const
  URLToken='https://sts.itau.com.br/api/oauth/token';
  URLCash='https://api.gateway.itau.com.br/cash_management/v2';          //registro sem Pix e baixa.
  URLPix='https://pix-pj.api.itau.com/recebimentos-pix/v1';              //registro com Pix (Bolecode).
  URLConsulta='https://secure.api.cloud.itau.com.br/boletoscash/v2';     //consulta.

function Centavos(V: Extended; Tamanho: Integer): String;
//valores do Itau: inteiro em centavos com zeros a esquerda (CurrToStrItau do ACBr: 17 posicoes).
begin
  Result:=IntToStr(Round(V*100));
  while Length(Result)<Tamanho do Result:='0'+Result;
end;

function Percentual(V: Extended): String;
//percentuais do Itau: 5 casas decimais sem ponto, 12 posicoes (PercToStrItau do ACBr).
begin
  Result:=IntToStr(Round(V*100000));
  while Length(Result)<12 do Result:='0'+Result;
end;

constructor TItauAPI.Create(DM: TDMFirenet; Conta: Integer; Log: TStrings);
begin
  inherited Create(DM,Conta,BANCO_ITAU,'Itaú',True,Log);
  if (FAgencia='') or (FContaCorrente='') or (FContaDigito='') then
  raise Exception.Create('Informe a agência, a conta e o dígito da conta do Itaú no cadastro da conta.');
  FHeaders.Values['x-itau-apikey']:=FClientID;
  NovoCorrelation;
end;

procedure TItauAPI.NovoCorrelation;
begin
  FHeaders.Values['x-itau-correlationID']:=TGUID.NewGuid.ToString.Replace('{','').Replace('}','').ToLower;
end;

function TItauAPI.Token: String;
begin
  Result:=TokenClientCredentials(URLToken,'');
end;

function TItauAPI.IdBeneficiario: String;
//agencia (4) + conta (7) + digito (1).
var A, C: String;
begin
  A:=FAgencia;
  while Length(A)<4 do A:='0'+A;
  C:=FContaCorrente;
  while Length(C)<7 do C:='0'+C;
  Result:=A+C+Copy(FContaDigito,1,1);
end;

function TItauAPI.NossoNumeroAPI: String;
//o BOL_NOSSONUMERO do Itau (PrepararBoleto) tem o numero (8) + DAC (1). A API usa os 8 (sem o DAC).
var N: String;
begin
  N:=SoDigitos(FDM.TBBoletosBOL_NOSSONUMERO.Value);
  if Length(N)>=8 then
  Result:=Copy(N,1,8) else
  begin
    Result:=FDM.TBBoletosBOL_CODIGO.Value.ToString;
    while Length(Result)<8 do Result:='0'+Result;
  end;
end;

function TItauAPI.Carteira: String;
begin
  Result:=IntToStr(FDM.TBBoletosBOL_CARTEIRACOD.Value);
  while Length(Result)<3 do Result:='0'+Result;
end;

function TItauAPI.ComPix: Boolean;
begin
  Result:=(FChavePix<>'') and (FChavePixTipo<>'NENHUM');
end;

function TItauAPI.MontarDadoBoleto: TJSONObject;
//dado_boleto (GeraDadoBoleto do ACBr) com o boleto aberto na TBBoletos.
var
  Pagador, Pessoa, TipoPessoa, Endereco, Individual, Multa, Juros, Divergente, Protesto: TJSONObject;
  Individuais: TJSONArray;
  Documento, CodJuros: String;
  Taxa, ValorMulta: Extended;
  Dias: Integer;
  DataJuros: TDate;
begin
  Result:=TJSONObject.Create;
  Result.AddPair('descricao_instrumento_cobranca',IfThen(ComPix,'boleto_pix','boleto'));
  Result.AddPair('tipo_boleto','a vista');
  Result.AddPair('codigo_carteira',TJSONNumber.Create(FDM.TBBoletosBOL_CARTEIRACOD.Value));
  Result.AddPair('valor_abatimento',Centavos(0,17));
  Result.AddPair('valor_total_titulo',Centavos(FDM.TBBoletosBOL_VALORTOTAL.AsExtended,17));
  //especie: 01 = DM (Firenet 02), 95 = DMI (Firenet 03).
  Result.AddPair('codigo_especie',IfThen(Copy(FDM.TBBoletosBOL_ESPECIEDOC.Value,1,2)='03','95','01'));
  if FDM.TBBoletosBOL_DTCADASTRO.IsNull then
  Result.AddPair('data_emissao',FormatDateTime('yyyy-mm-dd',Date)) else
  Result.AddPair('data_emissao',FormatDateTime('yyyy-mm-dd',FDM.TBBoletosBOL_DTCADASTRO.Value));
  if not ComPix then
  begin
    Result.AddPair('indicador_pagamento_parcial',TJSONBool.Create(False));
    Result.AddPair('desconto_expresso','False');
  end;

  Pagador:=TJSONObject.Create;
  Pessoa:=TJSONObject.Create;
  Pessoa.AddPair('nome_pessoa',TextoAPI(FDM.TBBoletosBOL_NOME.Value,50));
  TipoPessoa:=TJSONObject.Create;
  if FDM.TBBoletosBOL_TIPOPESSOA.Value='J' then
  begin
    Documento:=SoDigitos(FDM.TBBoletosBOL_CNPJ.Value);
    TipoPessoa.AddPair('codigo_tipo_pessoa','J');
    TipoPessoa.AddPair('numero_cadastro_nacional_pessoa_juridica',Documento);
  end else
  begin
    Documento:=SoDigitos(FDM.TBBoletosBOL_CPF.Value);
    TipoPessoa.AddPair('codigo_tipo_pessoa','F');
    TipoPessoa.AddPair('numero_cadastro_pessoa_fisica',Documento);
  end;
  Pessoa.AddPair('tipo_pessoa',TipoPessoa);
  Pagador.AddPair('pessoa',Pessoa);
  Endereco:=TJSONObject.Create;
  Endereco.AddPair('nome_logradouro',TextoAPI(Trim(FDM.TBBoletosBOL_ENDERECO.Value)+' '+Trim(FDM.TBBoletosBOL_NUMERO.Value),45));
  Endereco.AddPair('nome_bairro',TextoAPI(FDM.TBBoletosBOL_BAIRRO.Value,15));
  Endereco.AddPair('nome_cidade',TextoAPI(FDM.TBBoletosBOL_CIDADE.Value,20));
  Endereco.AddPair('sigla_UF',TextoAPI(FDM.TBBoletosBOL_ESTADO.Value,2));
  Endereco.AddPair('numero_CEP',SoDigitos(FDM.TBBoletosBOL_CEP.Value));
  Pagador.AddPair('endereco',Endereco);
  Result.AddPair('pagador',Pagador);

  Individuais:=TJSONArray.Create;
  Individual:=TJSONObject.Create;
  Individual.AddPair('numero_nosso_numero',NossoNumeroAPI);
  Individual.AddPair('data_vencimento',FormatDateTime('yyyy-mm-dd',FDM.TBBoletosBOL_DTVENCIMENTO.Value));
  Individual.AddPair('valor_titulo',Centavos(FDM.TBBoletosBOL_VALORTOTAL.AsExtended,17));
  Individual.AddPair('texto_uso_beneficiario','0');
  Individual.AddPair('texto_seu_numero',FDM.TBBoletosBOL_CODIGO.Value.ToString);
  Individuais.AddElement(Individual);
  Result.AddPair('dados_individuais_boleto',Individuais);

  //multa: 01 = valor fixo, 02 = percentual, 03 = isento. A partir do dia seguinte ao vencimento.
  Multa:=TJSONObject.Create;
  ValorMulta:=FDM.TBBoletosBOL_MULTA.AsExtended;
  if (ValorMulta>0) and (FDM.TBBoletosBOL_MULTATIPO.Value='VALOR FIXO') then
  begin
    Multa.AddPair('codigo_tipo_multa','01');
    Multa.AddPair('valor_multa',Centavos(ValorMulta,17));
  end else
  if (ValorMulta>0) and (FDM.TBBoletosBOL_MULTATIPO.Value='PERCENTUAL') then
  begin
    Multa.AddPair('codigo_tipo_multa','02');
    Multa.AddPair('percentual_multa',Percentual(ValorMulta));
  end else
  Multa.AddPair('codigo_tipo_multa','03');
  if Multa.Count>1 then
  begin
    if ComPix then
    Multa.AddPair('data_multa',FormatDateTime('yyyy-mm-dd',FDM.TBBoletosBOL_DTVENCIMENTO.Value+1)) else
    Multa.AddPair('quantidade_dias_multa',TJSONNumber.Create(1));
  end;
  Result.AddPair('multa',Multa);

  //juros: 93 = valor por dia, 91 = percentual diario, 90 = percentual mensal. Valor mensal vira valor diario (/30).
  Taxa:=FDM.TBBoletosBOL_MORAJUROS.AsExtended;
  CodJuros:='';
  if Taxa>0 then
  begin
    if FDM.TBBoletosBOL_MORATIPO.Value='VALOR DIA' then CodJuros:='93' else
    if FDM.TBBoletosBOL_MORATIPO.Value='VALOR MENSAL' then
    begin
      CodJuros:='93';
      Taxa:=Taxa/30;
    end else
    if FDM.TBBoletosBOL_MORATIPO.Value='TAXA DIARIA' then CodJuros:='91' else
    if FDM.TBBoletosBOL_MORATIPO.Value='TAXA MENSAL' then CodJuros:='90';
  end;
  if CodJuros<>'' then
  begin
    if FDM.TBBoletosBOL_DTJUROSAPOS.IsNull then
    DataJuros:=FDM.TBBoletosBOL_DTVENCIMENTO.Value+1 else
    DataJuros:=FDM.TBBoletosBOL_DTJUROSAPOS.Value;
    Juros:=TJSONObject.Create;
    Juros.AddPair('codigo_tipo_juros',CodJuros);
    if ComPix then
    Juros.AddPair('data_juros',FormatDateTime('yyyy-mm-dd',DataJuros)) else
    Juros.AddPair('quantidade_dias_juros',TJSONNumber.Create(Max(Trunc(DataJuros-FDM.TBBoletosBOL_DTVENCIMENTO.Value),1)));
    if CodJuros='93' then
    Juros.AddPair('valor_juros',Centavos(Taxa,17)) else
    Juros.AddPair('percentual_juros',Percentual(Taxa));
    Result.AddPair('juros',Juros);
  end;

  //recebimento divergente: 03 = nao aceita valor divergente (GerarRecebimentoDivergente do ACBr).
  Divergente:=TJSONObject.Create;
  Divergente.AddPair('codigo_tipo_autorizacao','03');
  Divergente.AddPair('codigo_tipo_recebimento','P');
  Result.AddPair('recebimento_divergente',Divergente);

  //protesto (dias depois do vencimento). As instrucoes de texto do Firenet nao viram instrucao de cobranca do Itau.
  Dias:=0;
  if ((FDM.TBBoletosBOL_PROTESTOTIPO.Value='PROTESTAR CORRIDO') or (FDM.TBBoletosBOL_PROTESTOTIPO.Value='PROTESTAR UTEIS')) and
     (not FDM.TBBoletosBOL_DTPROTESTO.IsNull) then
  Dias:=Max(Trunc(FDM.TBBoletosBOL_DTPROTESTO.Value-FDM.TBBoletosBOL_DTVENCIMENTO.Value),0);
  if Dias>0 then
  begin
    Protesto:=TJSONObject.Create;
    if not ComPix then Protesto.AddPair('codigo_tipo_protesto',TJSONNumber.Create(1));
    Protesto.AddPair('protesto','True');
    Protesto.AddPair('quantidade_dias_protesto',TJSONNumber.Create(Dias));
    Result.AddPair('protesto',Protesto);
  end;
end;

procedure TItauAPI.Registrar(Codigo: Integer; Resultados: TJSONArray);
var
  Corpo, Dados, Benef, QrCode, Boleto, Individual: TJSONObject;
  JSON: TJSONValue;
  Resposta, URL: String;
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

    Benef:=TJSONObject.Create;
    Benef.AddPair('id_beneficiario',IdBeneficiario);
    Corpo:=TJSONObject.Create;
    try
      if ComPix then
      begin
        //Bolecode: {etapa_processo_boleto, beneficiario, dado_boleto, dados_qrcode}.
        Corpo.AddPair('etapa_processo_boleto','efetivacao');
        Corpo.AddPair('beneficiario',Benef);
        Corpo.AddPair('dado_boleto',MontarDadoBoleto);
        QrCode:=TJSONObject.Create;
        QrCode.AddPair('chave',FChavePix);
        Corpo.AddPair('dados_qrcode',QrCode);
        URL:=URLPix+'/boletos-pix';
      end else
      begin
        //sem Pix: {data: {etapa_processo_boleto, codigo_canal_operacao, beneficiario, dado_boleto}}.
        Dados:=TJSONObject.Create;
        Dados.AddPair('etapa_processo_boleto','efetivacao');
        Dados.AddPair('codigo_canal_operacao','API');
        Dados.AddPair('beneficiario',Benef);
        Dados.AddPair('dado_boleto',MontarDadoBoleto);
        Corpo.AddPair('data',Dados);
        URL:=URLCash+'/boletos';
      end;
      NovoCorrelation;
      Resposta:=Requisitar('POST',URL,Corpo.ToJSON,Token,Status);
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
      if Assigned(JObjeto(Dados,'data')) then Dados:=JObjeto(Dados,'data');
      Boleto:=JObjeto(Dados,'dado_boleto');
      Individual:=JObjeto(Boleto,'dados_individuais_boleto');
      GravarRetorno(Codigo,IfThen(JTexto(Individual,'id_boleto_individual')<>'',JTexto(Individual,'id_boleto_individual'),NossoNumeroAPI),
        JTexto(Individual,'codigo_barras'),JTexto(Individual,'numero_linha_digitavel'),JTexto(Dados,'dados_qrcode.emv'));
    finally
      JSON.Free;
    end;

    AbrirBoleto(Codigo,Resultados);
    Resultados.AddElement(ResultadoBoleto(FDM,'EM ABERTO','BOLETO REGISTRADO COM SUCESSO.',0));
  except on ex:Exception do
    Resultados.AddElement(ResultadoAPI(Codigo,0,'','','',UpperCase(ex.Message),0));
  end;
end;

procedure TItauAPI.Detalhar(Codigo: Integer; Resultados: TJSONArray);
var
  JSON: TJSONValue;
  Lista: TJSONArray;
  Dados, Individual: TJSONObject;
  Resposta, Situacao, Mensagem: String;
  Status: Integer;
begin
  try
    if not AbrirBoleto(Codigo,Resultados) then Exit;
    NovoCorrelation;
    Resposta:=Requisitar('GET',URLConsulta+'/boletos?id_beneficiario='+IdBeneficiario+'&codigo_carteira='+Carteira+
                               '&nosso_numero='+NossoNumeroAPI+'&view=specific','',Token,Status);
    if Status<>200 then
    begin
      Resultados.AddElement(ResultadoBoleto(FDM,'',MensagemErro(Status,Resposta),0));
      Exit;
    end;
    JSON:=TJSONObject.ParseJSONValue(Resposta);
    try
      Dados:=nil;
      Lista:=JLista(JPrimeiro(JSON),'data');
      if Assigned(Lista) and (Lista.Count>0) and (Lista.Items[Lista.Count-1] is TJSONObject) then
      Dados:=TJSONObject(Lista.Items[Lista.Count-1]);
      if not Assigned(Dados) then
      begin
        Resultados.AddElement(ResultadoBoleto(FDM,'','BOLETO NÃO ENCONTRADO NO ITAÚ.',0));
        Exit;
      end;
      Individual:=JObjeto(Dados,'dado_boleto.dados_individuais_boleto');
      Situacao:=UpperCase(JTexto(Individual,'situacao_geral_boleto'));
      if FDM.TBBoletosBOL_STATUS.Value='A' then
      GravarRetorno(Codigo,IfThen(Registrado,'',NossoNumeroAPI),JTexto(Individual,'codigo_barras'),JTexto(Individual,'numero_linha_digitavel'),
        JTexto(Dados,'dado_boleto.qrcode_pix.emv'));
    finally
      JSON.Free;
    end;
    AbrirBoleto(Codigo,Resultados);
    Mensagem:='BOLETO DETALHADO COM SUCESSO. SITUAÇÃO NO BANCO: '+Situacao+'.';
    if (FDM.TBBoletosBOL_STATUS.Value='A') and ((Situacao='PAGA') or (Situacao='PAGO')) then
    Mensagem:=Mensagem+' USE O CONSULTAR PAGAMENTOS PARA BAIXAR.';
    Resultados.AddElement(ResultadoBoleto(FDM,Situacao,Mensagem,0));
  except on ex:Exception do
    Resultados.AddElement(ResultadoAPI(Codigo,0,'','','',UpperCase(ex.Message),0));
  end;
end;

procedure TItauAPI.Cancelar(Codigo: Integer; Resultados: TJSONArray);
//PATCH /boletos/{id_beneficiario}{carteira}{nosso numero}/baixa. O boleto do sistema continua como esta (como no Firenet).
var
  Resposta: String;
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
    NovoCorrelation;
    Resposta:=Requisitar('PATCH',URLCash+'/boletos/'+IdBeneficiario+Carteira+NossoNumeroAPI+'/baixa','{}',Token,Status);
    if (Status>=200) and (Status<300) then
    Resultados.AddElement(ResultadoBoleto(FDM,'BAIXADO','BOLETO BAIXADO NO BANCO. SE FOR O CASO, CANCELE TAMBÉM NO CADASTRO DE BOLETOS.',0)) else
    Resultados.AddElement(ResultadoBoleto(FDM,'',MensagemErro(Status,Resposta),0));
  except on ex:Exception do
    Resultados.AddElement(ResultadoAPI(Codigo,0,'','','',UpperCase(ex.Message),0));
  end;
end;

procedure TItauAPI.Liquidar(Codigo: Integer; Vendedor: Integer; const Apelido: String; Resultados: TJSONArray);
//pago = situacao PAGA/PAGO (ou BAIXA POR TER SIDO LIQUIDADO) ou pagamentos_cobranca preenchido; valor e data do pagamento.
var
  JSON: TJSONValue;
  Lista, Pagamentos: TJSONArray;
  Dados, Individual, Pagamento: TJSONObject;
  Resposta, Situacao: String;
  Status: Integer;
  ValorPago: Extended;
  DataPagamento: TDate;
  Pago: Boolean;
begin
  try
    if not AbrirBoleto(Codigo,Resultados) then Exit;
    if not Registrado then
    begin
      Resultados.AddElement(ResultadoBoleto(FDM,'','BOLETO AINDA NÃO REGISTRADO.',0));
      Exit;
    end;
    NovoCorrelation;
    Resposta:=Requisitar('GET',URLConsulta+'/boletos?id_beneficiario='+IdBeneficiario+'&codigo_carteira='+Carteira+
                               '&nosso_numero='+NossoNumeroAPI+'&view=specific','',Token,Status);
    if Status<>200 then
    begin
      Resultados.AddElement(ResultadoBoleto(FDM,'',MensagemErro(Status,Resposta),0));
      Exit;
    end;
    ValorPago:=0;
    DataPagamento:=0;
    JSON:=TJSONObject.ParseJSONValue(Resposta);
    try
      Dados:=nil;
      Lista:=JLista(JPrimeiro(JSON),'data');
      if Assigned(Lista) and (Lista.Count>0) and (Lista.Items[Lista.Count-1] is TJSONObject) then
      Dados:=TJSONObject(Lista.Items[Lista.Count-1]);
      if not Assigned(Dados) then
      begin
        Resultados.AddElement(ResultadoBoleto(FDM,'','BOLETO NÃO ENCONTRADO NO ITAÚ.',0));
        Exit;
      end;
      Individual:=JObjeto(Dados,'dado_boleto.dados_individuais_boleto');
      Situacao:=UpperCase(JTexto(Individual,'situacao_geral_boleto'));
      Pagamentos:=JLista(Dados,'dado_boleto.pagamentos_cobranca');
      if Assigned(Pagamentos) and (Pagamentos.Count>0) and (Pagamentos.Items[0] is TJSONObject) then
      begin
        Pagamento:=TJSONObject(Pagamentos.Items[0]);
        ValorPago:=JNumero(Pagamento,'valor_pago_total_cobranca');
        DataPagamento:=JData(JTexto(Pagamento,'data_inclusao_pagamento'));
      end;
    finally
      JSON.Free;
    end;

    Pago:=(Situacao='PAGA') or (Situacao='PAGO') or (Situacao='L') or (Situacao='LC') or (Situacao='BL') or
          (Situacao='BAIXA POR TER SIDO LIQUIDADO') or (ValorPago>0);
    if not Pago then
    begin
      if StartsText('BAIX',Situacao) then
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
