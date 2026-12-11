//Atualizacoes:
//2026.12.01 - Criada: API de cobranca v2 do Santander (collection_bill_management) sem o ACBr, com os campos do
//             ACBrBoletoW_Santander_API/ACBrBoletoRet_Santander_API. Certificado obrigatorio (mTLS); token client_credentials;
//             X-Application-Key = Client ID; workspace = CON_KEYUSER; covenantCode = CON_CONVENIO.
//             Registrar, detalhar, baixar no banco e liquidar (consulta de cada boleto marcado). Sem PDF.
//##############################################################################
// Notas para os testes (nada foi testado contra o banco ainda):             //
//  - Conta: CON_CLIENTID/CON_CLIENTSECRET da aplicacao no portal Santander,  //
//    CON_KEYUSER = workspace (obrigatorio), CON_CONVENIO = codigo do         //
//    convenio (covenantCode) e o certificado da integracao em PEM.           //
//  - bankNumber = BOL_CODIGO, SEM o digito (como o ACBr). Se o banco recusar //
//    o bankNumber, testar mandando o nosso numero com o DV.                  //
//  - O Santander so aceita multa em percentual e juros em taxa mensal: os    //
//    outros tipos sao convertidos antes de enviar (valor -> % do boleto,     //
//    taxa diaria x30).                                                       //
//  - Valores vao como texto ("10.50"), nao como numero.                      //
//  - Liquidacao: consulta /bills (situacao LIQUIDADO e paidValue) e depois   //
//    tipoConsulta=settlement para pegar a data do pagamento. Se a data nao   //
//    vier, a baixa usa a data de hoje: conferir.                             //
//  - Desconto e negativacao nao vao para o banco (igual ao Firenet).         //
//  - Sem PDF pela API (o botao some na tela).                                //
//##############################################################################
unit BoletosAPISantander;

interface

uses System.SysUtils, System.Classes, System.JSON, DataModFirenet, BoletosAPIBase;

type
  TSantanderAPI = class(TBancoAPI)
  private
    function Token: String;
    function NumeroBanco: String;
    function MontarBoleto: TJSONObject;
  public
    constructor Create(DM: TDMFirenet; Conta: Integer; Log: TStrings);
    procedure Registrar(Codigo: Integer; Resultados: TJSONArray); override;
    procedure Detalhar(Codigo: Integer; Resultados: TJSONArray); override;
    procedure Cancelar(Codigo: Integer; Resultados: TJSONArray); override;
    procedure Liquidar(Codigo: Integer; Vendedor: Integer; const Apelido: String; Resultados: TJSONArray); override;
  end;

const
  BANCO_SANTANDER=33;

implementation
uses System.Math, System.StrUtils, BoletosComum;

const
  URLBase='https://trust-open.api.santander.com.br/collection_bill_management/v2'; //sandbox: https://trust-sandbox.api.santander.com.br/...
  URLToken='https://trust-open.api.santander.com.br/auth/oauth/v2/token';

function Txt2(V: Extended): String;
//o Santander recebe valores como texto com ponto (ex.: "10.50").
begin
  Result:=FormatFloat('0.00',RoundTo(V,-2),TFormatSettings.Invariant);
end;

constructor TSantanderAPI.Create(DM: TDMFirenet; Conta: Integer; Log: TStrings);
begin
  inherited Create(DM,Conta,BANCO_SANTANDER,'Santander',True,Log);
  if FKeyUser='' then
  raise Exception.Create('Informe o workspace da cobrança do Santander no campo Key User do cadastro da conta.');
  if SoDigitos(FConvenio)='' then
  raise Exception.Create('Informe o código do convênio do Santander no campo convênio do cadastro da conta.');
  FHeaders.Values['X-Application-Key']:=FClientID;
end;

function TSantanderAPI.Token: String;
begin
  Result:=TokenClientCredentials(URLToken,'');
end;

function TSantanderAPI.NumeroBanco: String;
//nosso numero sem o digito (o Santander calcula), como o NossoNumero do titulo no ACBr: o codigo do boleto.
begin
  Result:=FDM.TBBoletosBOL_CODIGO.Value.ToString;
end;

function TSantanderAPI.MontarBoleto: TJSONObject;
//corpo do POST /workspaces/{workspace}/bank_slips (RequisicaoJson do ACBrBoletoW_Santander_API).
var
  Pagador, Chave: TJSONObject;
  Mensagens: TJSONArray;
  Documento, CEP, Instrucao: String;
  Dias, I: Integer;
  Juros, Multa: Extended;
begin
  Result:=TJSONObject.Create;
  Result.AddPair('nsuCode',NumeroBanco);
  Result.AddPair('environment','PRODUCAO');
  Result.AddPair('nsuDate',FormatDateTime('yyyy-mm-dd',Date));
  Result.AddPair('covenantCode',SoDigitos(FConvenio));
  Result.AddPair('bankNumber',NumeroBanco);
  Result.AddPair('clientNumber',FDM.TBBoletosBOL_CODIGO.Value.ToString);
  Result.AddPair('dueDate',FormatDateTime('yyyy-mm-dd',FDM.TBBoletosBOL_DTVENCIMENTO.Value));
  Result.AddPair('issueDate',FormatDateTime('yyyy-mm-dd',Date));
  Result.AddPair('nominalValue',Txt2(FDM.TBBoletosBOL_VALORTOTAL.AsExtended));
  if (not FDM.TBBoletosBOL_DTBAIXABANCO.IsNull) and (FDM.TBBoletosBOL_DTBAIXABANCO.Value>FDM.TBBoletosBOL_DTVENCIMENTO.Value) then
  Result.AddPair('writeOffQuantityDays',IntToStr(Trunc(FDM.TBBoletosBOL_DTBAIXABANCO.Value-FDM.TBBoletosBOL_DTVENCIMENTO.Value)));

  Pagador:=TJSONObject.Create;
  if FDM.TBBoletosBOL_TIPOPESSOA.Value='J' then Documento:=SoDigitos(FDM.TBBoletosBOL_CNPJ.Value) else Documento:=SoDigitos(FDM.TBBoletosBOL_CPF.Value);
  Pagador.AddPair('name',TextoAPI(FDM.TBBoletosBOL_NOME.Value,40));
  Pagador.AddPair('documentType',IfThen(Length(Documento)<=11,'CPF','CNPJ'));
  Pagador.AddPair('documentNumber',Documento);
  Pagador.AddPair('address',TextoAPI(Trim(FDM.TBBoletosBOL_ENDERECO.Value)+' '+Trim(FDM.TBBoletosBOL_NUMERO.Value),40));
  Pagador.AddPair('neighborhood',TextoAPI(FDM.TBBoletosBOL_BAIRRO.Value,30));
  Pagador.AddPair('city',TextoAPI(FDM.TBBoletosBOL_CIDADE.Value,20));
  Pagador.AddPair('state',TextoAPI(FDM.TBBoletosBOL_ESTADO.Value,2));
  CEP:=SoDigitos(FDM.TBBoletosBOL_CEP.Value);
  while Length(CEP)<8 do CEP:='0'+CEP;
  Pagador.AddPair('zipCode',Copy(CEP,1,5)+'-'+Copy(CEP,6,3));
  Result.AddPair('payer',Pagador);

  //especie: DM (Firenet 02) ou DMI (03), que o Santander chama de DUPLICATA_MERCANTIL.
  Result.AddPair('documentKind','DUPLICATA_MERCANTIL');

  //multa: o Santander so aceita percentual. Multa em valor fixo vira o percentual equivalente. Vale 1 dia depois do vencimento.
  Multa:=FDM.TBBoletosBOL_MULTA.AsExtended;
  if (Multa>0) and (FDM.TBBoletosBOL_MULTATIPO.Value='VALOR FIXO') and (FDM.TBBoletosBOL_VALORTOTAL.AsExtended>0) then
  Multa:=Multa/FDM.TBBoletosBOL_VALORTOTAL.AsExtended*100;
  if (Multa>0) and ((FDM.TBBoletosBOL_MULTATIPO.Value='PERCENTUAL') or (FDM.TBBoletosBOL_MULTATIPO.Value='VALOR FIXO')) then
  begin
    Result.AddPair('finePercentage',Txt2(Multa));
    Result.AddPair('fineQuantityDays','1');
  end else
  begin
    Result.AddPair('finePercentage','0.00');
    Result.AddPair('fineQuantityDays','0');
  end;

  //juros: o Santander so aceita taxa mensal. Taxa diaria vira mensal (x30); valor por dia/mes vira o percentual mensal equivalente.
  Juros:=FDM.TBBoletosBOL_MORAJUROS.AsExtended;
  if FDM.TBBoletosBOL_MORATIPO.Value='TAXA DIARIA' then Juros:=Juros*30 else
  if (FDM.TBBoletosBOL_MORATIPO.Value='VALOR DIA') and (FDM.TBBoletosBOL_VALORTOTAL.AsExtended>0) then
  Juros:=Juros*30/FDM.TBBoletosBOL_VALORTOTAL.AsExtended*100 else
  if (FDM.TBBoletosBOL_MORATIPO.Value='VALOR MENSAL') and (FDM.TBBoletosBOL_VALORTOTAL.AsExtended>0) then
  Juros:=Juros/FDM.TBBoletosBOL_VALORTOTAL.AsExtended*100 else
  if FDM.TBBoletosBOL_MORATIPO.Value<>'TAXA MENSAL' then Juros:=0;
  Result.AddPair('interestPercentage',Txt2(Juros));

  //protesto: SEM_PROTESTO, DIAS_CORRIDOS ou DIAS_UTEIS.
  Dias:=0;
  if ((FDM.TBBoletosBOL_PROTESTOTIPO.Value='PROTESTAR CORRIDO') or (FDM.TBBoletosBOL_PROTESTOTIPO.Value='PROTESTAR UTEIS')) and
     (not FDM.TBBoletosBOL_DTPROTESTO.IsNull) then
  Dias:=Max(Trunc(FDM.TBBoletosBOL_DTPROTESTO.Value-FDM.TBBoletosBOL_DTVENCIMENTO.Value),0);
  if Dias=0 then
  Result.AddPair('protestType','SEM_PROTESTO') else
  begin
    Result.AddPair('protestType',IfThen(FDM.TBBoletosBOL_PROTESTOTIPO.Value='PROTESTAR UTEIS','DIAS_UTEIS','DIAS_CORRIDOS'));
    Result.AddPair('protestQuantityDays',IntToStr(Dias));
  end;

  Result.AddPair('paymentType','REGISTRO');

  //Pix: chave da conta (EVP = aleatoria).
  if (FChavePix<>'') and (FChavePixTipo<>'') and (FChavePixTipo<>'NENHUM') then
  begin
    Chave:=TJSONObject.Create;
    if FChavePixTipo='ALEATORIA' then Chave.AddPair('type','EVP') else Chave.AddPair('type',FChavePixTipo);
    Chave.AddPair('dictKey',FChavePix);
    Result.AddPair('key',Chave);
  end;

  //mensagens: instrucoes 1 e 2 (Mensagem do titulo no Firenet).
  Mensagens:=TJSONArray.Create;
  for I:=1 to 2 do
  begin
    Instrucao:=Trim(FDM.TBBoletos.FieldByName('BOL_INSTRUCAO'+I.ToString).AsString);
    if Instrucao<>'' then Mensagens.Add(Instrucao);
  end;
  if Mensagens.Count>0 then Result.AddPair('messages',Mensagens) else Mensagens.Free;
end;

procedure TSantanderAPI.Registrar(Codigo: Integer; Resultados: TJSONArray);
var
  Corpo: TJSONObject;
  JSON: TJSONValue;
  Dados: TJSONObject;
  Resposta, Barras: String;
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
      Resposta:=Requisitar('POST',URLBase+'/workspaces/'+FKeyUser+'/bank_slips',Corpo.ToJSON,Token,Status);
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
      Barras:=JTexto(Dados,'barCode');
      if Barras='' then Barras:=JTexto(Dados,'barcode');
      GravarRetorno(Codigo,IfThen(JTexto(Dados,'bankNumber')<>'',JTexto(Dados,'bankNumber'),NumeroBanco),Barras,
        JTexto(Dados,'digitableLine'),JTexto(Dados,'qrCodePix'));
    finally
      JSON.Free;
    end;

    AbrirBoleto(Codigo,Resultados);
    Resultados.AddElement(ResultadoBoleto(FDM,'ATIVO','BOLETO REGISTRADO COM SUCESSO.',0));
  except on ex:Exception do
    Resultados.AddElement(ResultadoAPI(Codigo,0,'','','',UpperCase(ex.Message),0));
  end;
end;

procedure TSantanderAPI.Detalhar(Codigo: Integer; Resultados: TJSONArray);
//GET /bills/{convenio}.{nosso numero}?tipoConsulta=bankslip: situacao, barras, linha digitavel e Pix.
var
  JSON: TJSONValue;
  Dados: TJSONObject;
  Resposta, Situacao, Barras, Mensagem: String;
  Status: Integer;
begin
  try
    if not AbrirBoleto(Codigo,Resultados) then Exit;
    Resposta:=Requisitar('GET',URLBase+'/bills/'+SoDigitos(FConvenio)+'.'+NumeroBanco+'?tipoConsulta=bankslip','',Token,Status);
    if Status<>200 then
    begin
      Resultados.AddElement(ResultadoBoleto(FDM,'',MensagemErro(Status,Resposta),0));
      Exit;
    end;
    JSON:=TJSONObject.ParseJSONValue(Resposta);
    try
      Dados:=JPrimeiro(JSON);
      Situacao:=UpperCase(JTexto(Dados,'status'));
      Barras:=JTexto(Dados,'bankSlipData.barCode');
      if Barras='' then Barras:=JTexto(Dados,'bankSlipData.barcode');
      if Assigned(Dados) and (FDM.TBBoletosBOL_STATUS.Value='A') then
      GravarRetorno(Codigo,IfThen(Registrado,'',NumeroBanco),Barras,JTexto(Dados,'bankSlipData.digitableLine'),JTexto(Dados,'qrCodeData.qrCode'));
    finally
      JSON.Free;
    end;
    AbrirBoleto(Codigo,Resultados);
    Mensagem:='BOLETO DETALHADO COM SUCESSO. SITUAÇÃO NO BANCO: '+Situacao+'.';
    if (FDM.TBBoletosBOL_STATUS.Value='A') and (Situacao='LIQUIDADO') then
    Mensagem:=Mensagem+' USE O CONSULTAR PAGAMENTOS PARA BAIXAR.';
    Resultados.AddElement(ResultadoBoleto(FDM,Situacao,Mensagem,0));
  except on ex:Exception do
    Resultados.AddElement(ResultadoAPI(Codigo,0,'','','',UpperCase(ex.Message),0));
  end;
end;

procedure TSantanderAPI.Cancelar(Codigo: Integer; Resultados: TJSONArray);
//PATCH /workspaces/{workspace}/bank_slips com operation=BAIXAR. O boleto do sistema continua como esta (como no Firenet).
var
  Corpo: TJSONObject;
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
    Corpo:=TJSONObject.Create;
    try
      Corpo.AddPair('covenantCode',SoDigitos(FConvenio));
      Corpo.AddPair('bankNumber',NumeroBanco);
      Corpo.AddPair('operation','BAIXAR');
      Resposta:=Requisitar('PATCH',URLBase+'/workspaces/'+FKeyUser+'/bank_slips',Corpo.ToJSON,Token,Status);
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

procedure TSantanderAPI.Liquidar(Codigo: Integer; Vendedor: Integer; const Apelido: String; Resultados: TJSONArray);
//GET /bills?beneficiaryCode&bankNumber traz a situacao e o valor pago (_content); a data do pagamento vem na consulta
//tipoConsulta=settlement (settlementData), como no Enviar do ACBrBoletoW_Santander_API.
var
  JSON: TJSONValue;
  Dados, Liquidacao: TJSONObject;
  Resposta, Situacao: String;
  Status: Integer;
  ValorPago: Extended;
  DataPagamento: TDate;
begin
  try
    if not AbrirBoleto(Codigo,Resultados) then Exit;
    if not Registrado then
    begin
      Resultados.AddElement(ResultadoBoleto(FDM,'','BOLETO AINDA NÃO REGISTRADO.',0));
      Exit;
    end;

    Resposta:=Requisitar('GET',URLBase+'/bills?beneficiaryCode='+SoDigitos(FConvenio)+'&bankNumber='+NumeroBanco,'',Token,Status);
    if Status<>200 then
    begin
      Resultados.AddElement(ResultadoBoleto(FDM,'',MensagemErro(Status,Resposta),0));
      Exit;
    end;
    JSON:=TJSONObject.ParseJSONValue(Resposta);
    try
      Dados:=JPrimeiro(JSON);
      if Assigned(JObjeto(Dados,'_content')) then Dados:=JObjeto(Dados,'_content');
      Situacao:=UpperCase(JTexto(Dados,'status'));
      ValorPago:=JNumero(Dados,'paidValue');
    finally
      JSON.Free;
    end;

    if Situacao='BAIXADO' then
    begin
      Resultados.AddElement(ResultadoBoleto(FDM,Situacao,'ESTE BOLETO FOI BAIXADO NO BANCO.',FDM.TBBoletosBOL_VALORPAGO.AsExtended));
      Exit;
    end;
    if Situacao<>'LIQUIDADO' then
    begin
      Resultados.AddElement(ResultadoBoleto(FDM,Situacao,'ESTE BOLETO AINDA NÃO FOI PAGO. ('+Situacao+')',0));
      Exit;
    end;

    DataPagamento:=0;
    Resposta:=Requisitar('GET',URLBase+'/bills/'+SoDigitos(FConvenio)+'.'+NumeroBanco+'?tipoConsulta=settlement','',Token,Status);
    if Status=200 then
    begin
      JSON:=TJSONObject.ParseJSONValue(Resposta);
      try
        Liquidacao:=JObjeto(JPrimeiro(JSON),'settlementData');
        DataPagamento:=JData(JTexto(Liquidacao,'settlementDate'));
        if ValorPago=0 then ValorPago:=JNumero(Liquidacao,'settlementCreditedValue');
      finally
        JSON.Free;
      end;
    end;

    BaixarPago(Codigo,Situacao,DataPagamento,ValorPago,Vendedor,Apelido,Resultados);
  except on ex:Exception do
    Resultados.AddElement(ResultadoAPI(Codigo,0,'','','',UpperCase(ex.Message),0));
  end;
end;

end.
