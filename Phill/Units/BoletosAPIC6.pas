//Atualizacoes:
//2026.12.01 - Criada: API de boletos v2 do C6 Bank (baas-api.c6bank.info/v2/bank_slips) sem o ACBr, com os campos do
//             ACBrBoletoW_C6_V2/ACBrBoletoRet_C6_V2. Certificado obrigatorio (mTLS); token client_credentials em /v1/auth.
//             O C6 gera o nosso numero, as barras e a linha digitavel; o id do boleto no banco fica no BOL_CODIGOSOLICITACAO
//             (usado na consulta e no cancelamento). Registrar, detalhar, cancelar no banco e liquidar (consulta de cada
//             boleto marcado). Sem PDF.
//##############################################################################
// Notas para os testes (nada foi testado contra o banco ainda):             //
//  - Conta: CON_CLIENTID/CON_CLIENTSECRET e o certificado da integracao.     //
//  - A carteira do boleto precisa ser 15, 16 ou 21; so na 16 vai o nosso     //
//    numero (nas outras o C6 gera).                                          //
//  - O C6 gera nosso numero, barras e linha digitavel, e o id dele fica no   //
//    BOL_CODIGOSOLICITACAO (consulta GET /{id}, cancelamento PUT             //
//    /{id}/cancel). O BoletosCalculos nao tem o 336, entao gravar o boleto   //
//    de novo nao troca esses numeros.                                        //
//  - your_number = BOL_CODIGO (ate 10 digitos).                              //
//  - Pix so com chave aleatoria (EVP) na conta.                              //
//  - Cabecalho partner-software-name = "Phill". Se o C6 exigir um nome       //
//    cadastrado, ele recusa e a mensagem aparece nos Resultados.             //
//  - Pago = status PAID; data e valor vem do payments[0]: conferir o nome    //
//    dos campos no primeiro retorno real.                                    //
//  - Sem PDF pela API.                                                       //
//##############################################################################
unit BoletosAPIC6;

interface

uses System.SysUtils, System.Classes, System.JSON, DataModFirenet, BoletosAPIBase;

type
  TC6API = class(TBancoAPI)
  private
    function Token: String;
    function MontarBoleto: TJSONObject;
    procedure GravarDoBanco(Codigo: Integer; Dados: TJSONObject);
    function Consultar(out Dados: TJSONObject; out Mensagem: String): TJSONValue;
  public
    constructor Create(DM: TDMFirenet; Conta: Integer; Log: TStrings);
    procedure Registrar(Codigo: Integer; Resultados: TJSONArray); override;
    procedure Detalhar(Codigo: Integer; Resultados: TJSONArray); override;
    procedure Cancelar(Codigo: Integer; Resultados: TJSONArray); override;
    procedure Liquidar(Codigo: Integer; Vendedor: Integer; const Apelido: String; Resultados: TJSONArray); override;
  end;

const
  BANCO_C6=336;

implementation
uses System.Math, System.StrUtils, BoletosComum;

const
  URLBase='https://baas-api.c6bank.info/v2/bank_slips';  //sandbox: https://baas-api-sandbox.c6bank.info/v2/bank_slips
  URLToken='https://baas-api.c6bank.info/v1/auth';

constructor TC6API.Create(DM: TDMFirenet; Conta: Integer; Log: TStrings);
begin
  inherited Create(DM,Conta,BANCO_C6,'C6 Bank',True,Log);
  FHeaders.Values['partner-software-name']:='Phill';
end;

function TC6API.Token: String;
begin
  Result:=TokenClientCredentials(URLToken,'');
end;

function TC6API.MontarBoleto: TJSONObject;
//corpo do POST /v2/bank_slips/ (RequisicaoJson do ACBrBoletoW_C6_V2). Carteira (billing_scheme): 15 ou 21 = o banco emite e
//gera o nosso numero; 16 = o cliente emite (o nosso numero vai junto: o codigo do boleto).
var
  Pagador, Endereco, Metodo, Slip, Pix, Taxas: TJSONObject;
  Mensagens: TJSONArray;
  Documento, Numero, Instrucao: String;
  Carteira, I: Integer;
  Taxa, Multa: Extended;
begin
  Carteira:=FDM.TBBoletosBOL_CARTEIRACOD.Value;
  if (Carteira<>15) and (Carteira<>16) and (Carteira<>21) then
  raise Exception.Create('A carteira do boleto no C6 deve ser 15, 16 ou 21.');

  Result:=TJSONObject.Create;
  Result.AddPair('amount',Valor2(FDM.TBBoletosBOL_VALORTOTAL.AsExtended));
  Result.AddPair('due_date',FormatDateTime('yyyy-mm-dd',FDM.TBBoletosBOL_DTVENCIMENTO.Value));
  Result.AddPair('description','BOLETO '+FDM.TBBoletosBOL_CODIGO.Value.ToString);
  //dias depois do vencimento ate a baixa automatica (DataLimitePagto).
  Result.AddPair('days_after_due_date',TJSONNumber.Create(Max(FDM.TBBoletosBOL_DIASBAIXA.Value,0)));

  if FDM.TBBoletosBOL_TIPOPESSOA.Value='J' then Documento:=SoDigitos(FDM.TBBoletosBOL_CNPJ.Value) else Documento:=SoDigitos(FDM.TBBoletosBOL_CPF.Value);
  Numero:=Trim(FDM.TBBoletosBOL_NUMERO.Value);
  if StrToInt64Def(SoDigitos(Numero),0)=0 then Numero:='' else Numero:=', '+Numero;
  Pagador:=TJSONObject.Create;
  Pagador.AddPair('name',TextoAPI(FDM.TBBoletosBOL_NOME.Value,40));
  Pagador.AddPair('tax_id',Documento);
  Endereco:=TJSONObject.Create;
  Endereco.AddPair('city',TextoAPI(FDM.TBBoletosBOL_CIDADE.Value,40));
  Endereco.AddPair('state',UpperCase(TextoAPI(FDM.TBBoletosBOL_ESTADO.Value,2)));
  Endereco.AddPair('address',TextoAPI(Trim(FDM.TBBoletosBOL_ENDERECO.Value)+Numero,40));
  Endereco.AddPair('zip_code',Copy(SoDigitos(FDM.TBBoletosBOL_CEP.Value),1,8));
  Endereco.AddPair('neighborhood',TextoAPI(FDM.TBBoletosBOL_BAIRRO.Value,40));
  Pagador.AddPair('address',Endereco);
  Result.AddPair('payer',Pagador);

  Slip:=TJSONObject.Create;
  Slip.AddPair('billing_scheme',IntToStr(Carteira));
  if Carteira=16 then
  begin
    if Length(FDM.TBBoletosBOL_CODIGO.Value.ToString)>10 then
    raise Exception.Create('No C6, o nosso número tem no máximo 10 dígitos.');
    Slip.AddPair('our_number',FDM.TBBoletosBOL_CODIGO.Value.ToString);
  end;
  if Length(FDM.TBBoletosBOL_CODIGO.Value.ToString)<=10 then
  Slip.AddPair('your_number',FDM.TBBoletosBOL_CODIGO.Value.ToString);
  //instrucoes 1 a 4 (ate 80 caracteres).
  Mensagens:=TJSONArray.Create;
  for I:=1 to 4 do
  begin
    Instrucao:=TextoAPI(FDM.TBBoletos.FieldByName('BOL_INSTRUCAO'+I.ToString).AsString,80);
    if Instrucao<>'' then Mensagens.Add(Instrucao);
  end;
  if Mensagens.Count>0 then Slip.AddPair('instructions',Mensagens) else Mensagens.Free;
  Metodo:=TJSONObject.Create;
  Metodo.AddPair('bank_slip',Slip);
  //Pix: o C6 so aceita chave aleatoria (EVP).
  if (FChavePix<>'') and (FChavePixTipo='ALEATORIA') then
  begin
    Pix:=TJSONObject.Create;
    Pix.AddPair('key',FChavePix);
    Pix.AddPair('type','EVP');
    Metodo.AddPair('pix',Pix);
  end;
  Result.AddPair('payment_method',Metodo);

  //multa e juros a partir do dia seguinte ao vencimento. Juros: VALUE_PER_DAY ou MONTHLY_PERCENTAGE (taxa diaria x30, valor mensal /30).
  Taxas:=TJSONObject.Create;
  Multa:=FDM.TBBoletosBOL_MULTA.AsExtended;
  if (Multa>0) and ((FDM.TBBoletosBOL_MULTATIPO.Value='PERCENTUAL') or (FDM.TBBoletosBOL_MULTATIPO.Value='VALOR FIXO')) then
  begin
    Taxas.AddPair('fine_type',IfThen(FDM.TBBoletosBOL_MULTATIPO.Value='VALOR FIXO','FIXED_VALUE','PERCENTAGE'));
    Taxas.AddPair('fine_value',Valor2(Multa));
    Taxas.AddPair('fine_deadline',TJSONNumber.Create(1));
  end;
  Taxa:=FDM.TBBoletosBOL_MORAJUROS.AsExtended;
  if (Taxa>0) and ((FDM.TBBoletosBOL_MORATIPO.Value='VALOR DIA') or (FDM.TBBoletosBOL_MORATIPO.Value='VALOR MENSAL')) then
  begin
    if FDM.TBBoletosBOL_MORATIPO.Value='VALOR MENSAL' then Taxa:=Taxa/30;
    Taxas.AddPair('interest_type','VALUE_PER_DAY');
    Taxas.AddPair('interest_value',Valor2(Taxa));
    Taxas.AddPair('interest_deadline',TJSONNumber.Create(1));
  end else
  if (Taxa>0) and ((FDM.TBBoletosBOL_MORATIPO.Value='TAXA MENSAL') or (FDM.TBBoletosBOL_MORATIPO.Value='TAXA DIARIA')) then
  begin
    if FDM.TBBoletosBOL_MORATIPO.Value='TAXA DIARIA' then Taxa:=Taxa*30;
    Taxas.AddPair('interest_type','MONTHLY_PERCENTAGE');
    Taxas.AddPair('interest_value',Valor2(Taxa));
    Taxas.AddPair('interest_deadline',TJSONNumber.Create(1));
  end;
  //desconto nao vai para o banco (como no Firenet).
  if Taxas.Count>0 then Result.AddPair('fees',Taxas) else Taxas.Free;
end;

procedure TC6API.GravarDoBanco(Codigo: Integer; Dados: TJSONObject);
//o C6 gera o nosso numero, as barras e a linha: grava tudo (e o id, que marca o boleto como registrado).
var NossoNumero: String;
begin
  GravarRetorno(Codigo,JTexto(Dados,'id'),JTexto(Dados,'payment_method.bank_slip.bar_code'),
    JTexto(Dados,'payment_method.bank_slip.digitable_line'),JTexto(Dados,'payment_method.pix.qr_code'));
  NossoNumero:=SoDigitos(JTexto(Dados,'payment_method.bank_slip.our_number'));
  if NossoNumero<>'' then
  begin
    FDM.Query1.Close;
    FDM.Query1.SQL.Clear;
    FDM.Query1.SQL.Add('update BOLETOS set BOL_NOSSONUMERO=:nossonumero where BOL_CODIGO=:codigo and BOL_STATUS=''A''');
    FDM.Query1.ParamByName('nossonumero').AsString:=NossoNumero;
    FDM.Query1.ParamByName('codigo').AsInteger:=Codigo;
    FDM.Query1.ExecSQL;
  end;
end;

procedure TC6API.Registrar(Codigo: Integer; Resultados: TJSONArray);
var
  Corpo: TJSONObject;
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
      Resposta:=Requisitar('POST',URLBase+'/',Corpo.ToJSON,Token,Status);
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
      if Assigned(JPrimeiro(JSON)) then GravarDoBanco(Codigo,JPrimeiro(JSON));
    finally
      JSON.Free;
    end;

    AbrirBoleto(Codigo,Resultados);
    if Registrado then
    Resultados.AddElement(ResultadoBoleto(FDM,'CREATED','BOLETO REGISTRADO COM SUCESSO.',0)) else
    Resultados.AddElement(ResultadoBoleto(FDM,'','BOLETO ENVIADO, MAS O C6 NÃO DEVOLVEU O ID. VERIFIQUE O RETORNO DO BANCO.',0));
  except on ex:Exception do
    Resultados.AddElement(ResultadoAPI(Codigo,0,'','','',UpperCase(ex.Message),0));
  end;
end;

function TC6API.Consultar(out Dados: TJSONObject; out Mensagem: String): TJSONValue;
//GET /v2/bank_slips/{id}. O chamador libera o JSON.
var
  Resposta: String;
  Status: Integer;
begin
  Result:=nil;
  Dados:=nil;
  Mensagem:='';
  if FDM.TBBoletosBOL_CODIGOSOLICITACAO.Value='' then
  begin
    Mensagem:='BOLETO AINDA NÃO REGISTRADO.';
    Exit;
  end;
  Resposta:=Requisitar('GET',URLBase+'/'+FDM.TBBoletosBOL_CODIGOSOLICITACAO.Value,'',Token,Status);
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
    Mensagem:='RETORNO INESPERADO DO C6. VERIFIQUE O RETORNO DO BANCO.';
  end;
end;

procedure TC6API.Detalhar(Codigo: Integer; Resultados: TJSONArray);
var
  JSON: TJSONValue;
  Dados: TJSONObject;
  Situacao, Mensagem: String;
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
      Situacao:=UpperCase(JTexto(Dados,'status'));
      if FDM.TBBoletosBOL_STATUS.Value='A' then GravarDoBanco(Codigo,Dados);
    finally
      JSON.Free;
    end;
    AbrirBoleto(Codigo,Resultados);
    Mensagem:='BOLETO DETALHADO COM SUCESSO. SITUAÇÃO NO BANCO: '+Situacao+'.';
    if (FDM.TBBoletosBOL_STATUS.Value='A') and (Situacao='PAID') then
    Mensagem:=Mensagem+' USE O CONSULTAR PAGAMENTOS PARA BAIXAR.';
    Resultados.AddElement(ResultadoBoleto(FDM,Situacao,Mensagem,0));
  except on ex:Exception do
    Resultados.AddElement(ResultadoAPI(Codigo,0,'','','',UpperCase(ex.Message),0));
  end;
end;

procedure TC6API.Cancelar(Codigo: Integer; Resultados: TJSONArray);
//PUT /v2/bank_slips/{id}/cancel. O boleto do sistema continua como esta (como no Firenet).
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
    if FDM.TBBoletosBOL_CODIGOSOLICITACAO.Value='' then
    begin
      Resultados.AddElement(ResultadoBoleto(FDM,'','BOLETO AINDA NÃO REGISTRADO.',0));
      Exit;
    end;
    Resposta:=Requisitar('PUT',URLBase+'/'+FDM.TBBoletosBOL_CODIGOSOLICITACAO.Value+'/cancel','',Token,Status);
    if (Status>=200) and (Status<300) then
    Resultados.AddElement(ResultadoBoleto(FDM,'CANCELLED','BOLETO CANCELADO NO BANCO. SE FOR O CASO, CANCELE TAMBÉM NO CADASTRO DE BOLETOS.',0)) else
    Resultados.AddElement(ResultadoBoleto(FDM,'',MensagemErro(Status,Resposta),0));
  except on ex:Exception do
    Resultados.AddElement(ResultadoAPI(Codigo,0,'','','',UpperCase(ex.Message),0));
  end;
end;

procedure TC6API.Liquidar(Codigo: Integer; Vendedor: Integer; const Apelido: String; Resultados: TJSONArray);
//pago = status PAID; data e valor do primeiro pagamento (payments).
var
  JSON: TJSONValue;
  Dados, Pagamento: TJSONObject;
  Situacao, Mensagem, Data: String;
  ValorPago: Extended;
  DataPagamento: TDate;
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
      Situacao:=UpperCase(JTexto(Dados,'status'));
      Pagamento:=JObjeto(Dados,'payments');
      ValorPago:=JNumero(Pagamento,'amount');
      Data:=JTexto(Pagamento,'payment_date');
      if Data='' then Data:=JTexto(Pagamento,'date');
      DataPagamento:=JData(Data);
    finally
      JSON.Free;
    end;

    if (Situacao='CANCELLED') or (Situacao='CANCELED') or (Situacao='EXPIRED') then
    begin
      Resultados.AddElement(ResultadoBoleto(FDM,Situacao,'ESTE BOLETO FOI CANCELADO OU EXPIROU NO BANCO.',FDM.TBBoletosBOL_VALORPAGO.AsExtended));
      Exit;
    end;
    if Situacao<>'PAID' then
    begin
      Resultados.AddElement(ResultadoBoleto(FDM,Situacao,'ESTE BOLETO AINDA NÃO FOI PAGO. ('+Situacao+')',0));
      Exit;
    end;
    BaixarPago(Codigo,Situacao,DataPagamento,ValorPago,Vendedor,Apelido,Resultados);
  except on ex:Exception do
    Resultados.AddElement(ResultadoAPI(Codigo,0,'','','',UpperCase(ex.Message),0));
  end;
end;

end.
