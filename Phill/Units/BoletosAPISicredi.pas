//Atualizacoes:
//2026.12.01 - Criada: API de cobranca (boleto hibrido, com Pix) do Sicredi (api-parceiro) sem o ACBr: Indy + OpenSSL.
//             Autenticacao pelo x-api-key (CON_KEYUSER) e pelo usuario/senha da cobranca (CON_CLIENTID/CON_CLIENTSECRET).
//             O certificado (CON_CERTIFICADOCRT/CON_CERTIFICADOKEY) e opcional: se a conta tiver, vai junto (mTLS).
//             Port do FormBoletosAPIRegistro do Firenet (ConfigurarBancoSicredi, LiquidacaoSicredi e CancelamentoSicredi), com os
//             campos do ACBrBoletoW_Sicredi_APIV2/ACBrBoletoRet_Sicredi_APIV2: registrar, detalhar, baixar no banco e liquidar
//             (consulta de cada boleto marcado), mais o PDF.
//##############################################################################
// Notas para os testes:                                                     //
//  - Conta: CON_CLIENTID = usuario, CON_CLIENTSECRET = codigo de acesso,     //
//    CON_KEYUSER = x-api-key, CON_AGENCIA = cooperativa, CON_CONVENIO =      //
//    posto (2), CON_CEDENTE = codigo do beneficiario (5). Certificado        //
//    opcional.                                                               //
//  - Nosso numero = os 9 digitos do BOL_NOSSONUMERO.                         //
//  - Multa em valor fixo vira percentual (o Sicredi so aceita percentual).   //
//  - Conferir no primeiro teste: o PDF (GET /boletos/pdf?linhaDigitavel=) e  //
//    a baixa pelo PATCH do TIdHTTP.                                          //
//##############################################################################
unit BoletosAPISicredi;

interface

uses System.SysUtils, System.Classes, System.JSON, IdHTTP, DataModFirenet;

type
  TSicrediAPI = class
  private
    FDM: TDMFirenet;
    FConta: Integer;
    FUsuario, FSenha, FChaveAPI: String;
    FCooperativa: String;      //CON_AGENCIA (4 digitos).
    FPosto: String;            //CON_CONVENIO (2 digitos).
    FBeneficiario: String;     //CON_CEDENTE (codigo do beneficiario, 5 digitos).
    FArquivoCRT, FArquivoKEY: String;
    FLog: TStrings;
    function CriarHTTP: TIdHTTP;
    function Token: String;
    function Requisitar(const Metodo, Caminho, Corpo: String; out Status: Integer; Beneficiario: Boolean = False): String;
    function RequisitarArquivo(const Caminho: String; out Status: Integer; out Texto: String): TBytes;
    function AbrirBoleto(Codigo: Integer; Resultados: TJSONArray): Boolean;
    function NossoNumeroAPI: String;
    function MontarBoleto: TJSONObject;
    function ConsultarDetalhe(out Detalhe: TJSONObject; out Mensagem: String): Boolean;
    procedure AtualizarPeloRetorno(Codigo: Integer; Retorno: TJSONObject; const CampoPix: String);
  public
    constructor Create(DM: TDMFirenet; Conta: Integer; Log: TStrings);
    destructor Destroy; override;
    procedure Registrar(Codigo: Integer; Resultados: TJSONArray);
    procedure Detalhar(Codigo: Integer; Resultados: TJSONArray);
    procedure Cancelar(Codigo: Integer; Resultados: TJSONArray);
    procedure Liquidar(Codigo: Integer; Vendedor: Integer; const Apelido: String; Resultados: TJSONArray);
    function PDF(Codigo: Integer): String;
  end;

const
  BANCO_SICREDI=748;

implementation
uses System.IOUtils, System.Math, System.StrUtils, System.SyncObjs, System.Generics.Collections, System.NetEncoding,
  IdSSLOpenSSL, BoletosComum;

const
  URLBase='https://api-parceiro.sicredi.com.br/cobranca/boleto/v1'; //sandbox: https://api-parceiro.sicredi.com.br/sb/cobranca/boleto/v1
  URLToken='https://api-parceiro.sicredi.com.br/auth/openapi/token';
  Escopo='cobranca'; //o mesmo do ConfigurarBancoSicredi do Firenet.
  TamanhoLog=4000;

type
  TTokenSicredi=record
    Token: String;
    Validade: TDateTime;
  end;

var
  //token guardado por cooperativa + beneficiario + usuario ate perto de vencer.
  Tokens: TDictionary<String,TTokenSicredi>;
  TokensLock: TCriticalSection;

function Texto(Obj: TJSONObject; const Caminho: String): String;
//valor pelo caminho (ex.: 'dadosLiquidacao.data'); vazio se nao existir ou vier null.
var V: TJSONValue;
begin
  Result:='';
  if not Assigned(Obj) then Exit;
  V:=Obj.FindValue(Caminho);
  if Assigned(V) and not (V is TJSONNull) and not (V is TJSONObject) and not (V is TJSONArray) then
  Result:=V.Value;
end;

function Numero(Obj: TJSONObject; const Caminho: String): Extended;
var V: TJSONValue;
begin
  Result:=0;
  if not Assigned(Obj) then Exit;
  V:=Obj.FindValue(Caminho);
  if V is TJSONNumber then Result:=TJSONNumber(V).AsDouble else
  if V is TJSONString then Result:=StrToFloatDef(V.Value,0,TFormatSettings.Invariant);
end;

function DataISO(const Valor: String): TDate;
//aaaa-mm-dd (pode vir com a hora depois). Invalida = 0.
var D: TDateTime;
begin
  if TryEncodeDate(StrToIntDef(Copy(Valor,1,4),0),StrToIntDef(Copy(Valor,6,2),0),StrToIntDef(Copy(Valor,9,2),0),D) then
  Result:=D else
  Result:=0;
end;

function MensagemErro(Status: Integer; const Resposta: String): String;
//erro do Sicredi: {"error":..., "message":..., "code":...} ou {"erros":[{"status":..., "message":...}]};
//do token: {"error":..., "error_description":...}.
var
  JSON: TJSONValue;
  Erros: TJSONValue;
  Erro: TJSONValue;
begin
  Result:='';
  JSON:=TJSONObject.ParseJSONValue(Resposta);
  try
    if JSON is TJSONObject then
    begin
      Result:=Texto(TJSONObject(JSON),'message');
      if Result='' then Result:=Trim(Texto(TJSONObject(JSON),'error')+' '+Texto(TJSONObject(JSON),'error_description'));
      Erros:=TJSONObject(JSON).FindValue('erros');
      if Erros is TJSONArray then
      for Erro in TJSONArray(Erros) do
      if Erro is TJSONObject then
      Result:=Trim(Result+' '+Texto(TJSONObject(Erro),'message')+'.');
    end;
  finally
    JSON.Free;
  end;
  if Result='' then Result:=Copy(Resposta,1,300);
  Result:='ERRO '+Status.ToString+' DO SICREDI. '+Trim(Result);
end;

function Zeros(const Valor: String; Tamanho: Integer): String;
begin
  Result:=SoDigitos(Valor);
  while Length(Result)<Tamanho do Result:='0'+Result;
end;

{ TSicrediAPI }

constructor TSicrediAPI.Create(DM: TDMFirenet; Conta: Integer; Log: TStrings);
//le as credenciais da conta. O certificado, se houver, e gravado em arquivos temporarios (o OpenSSL do Indy le de arquivo).
var
  Base, SQL, Posto: String;
  CRT, KEY: TBytes;
  TemColunas: Boolean;
begin
  inherited Create;
  FDM:=DM;
  FConta:=Conta;
  FLog:=Log;

  TemColunas:=ColunasCertificadoAPI(FDM);
  SQL:='select CON_BANCO, CON_CLIENTID, CON_CLIENTSECRET, CON_KEYUSER, CON_AGENCIA, CON_CONVENIO, CON_CEDENTE';
  if TemColunas then SQL:=SQL+', CON_CERTIFICADOCRT, CON_CERTIFICADOKEY';
  FDM.Query1.Close;
  FDM.Query1.SQL.Clear;
  FDM.Query1.SQL.Add(SQL+' from CONTAS where CON_CODIGO=:codigo');
  FDM.Query1.ParamByName('codigo').AsInteger:=Conta;
  FDM.Query1.Open;
  if FDM.Query1.IsEmpty then
  raise Exception.Create('Conta não encontrada.');
  if FDM.Query1.FieldByName('CON_BANCO').AsInteger<>BANCO_SICREDI then
  raise Exception.Create('Esta conta não é do Sicredi.');

  FUsuario:=Trim(FDM.Query1.FieldByName('CON_CLIENTID').AsString);
  FSenha:=Trim(FDM.Query1.FieldByName('CON_CLIENTSECRET').AsString);
  FChaveAPI:=Trim(FDM.Query1.FieldByName('CON_KEYUSER').AsString);
  FCooperativa:=Zeros(FDM.Query1.FieldByName('CON_AGENCIA').AsString,4);
  Posto:=SoDigitos(FDM.Query1.FieldByName('CON_CONVENIO').AsString);
  FPosto:=Zeros(Posto,2);
  FBeneficiario:=Zeros(FDM.Query1.FieldByName('CON_CEDENTE').AsString,5);
  if TemColunas then
  begin
    CRT:=FDM.Query1.FieldByName('CON_CERTIFICADOCRT').AsBytes;
    KEY:=FDM.Query1.FieldByName('CON_CERTIFICADOKEY').AsBytes;
  end;
  FDM.Query1.Close;

  if FChaveAPI='' then
  raise Exception.Create('Informe a chave de acesso da API do Sicredi (x-api-key) no campo Key User do cadastro da conta.');
  if (FUsuario='') or (FSenha='') then
  raise Exception.Create('Informe o usuário (Client ID) e o código de acesso (Client Secret) da cobrança do Sicredi no cadastro da conta.');
  if (SoDigitos(FCooperativa)='0000') or (FBeneficiario='00000') then
  raise Exception.Create('Informe a agência (cooperativa) e o cedente (código do beneficiário) no cadastro da conta.');
  if (Posto='') or (Length(FPosto)<>2) then
  raise Exception.Create('Informe o posto do Sicredi (2 dígitos) no campo convênio do cadastro da conta.');

  if (Length(CRT)>0) and (Length(KEY)>0) then
  begin
    Base:=TPath.Combine(TPath.GetTempPath,'phill_sicredi_'+TGUID.NewGuid.ToString.Replace('{','').Replace('}',''));
    FArquivoCRT:=Base+'.crt';
    FArquivoKEY:=Base+'.key';
    TFile.WriteAllBytes(FArquivoCRT,CRT);
    TFile.WriteAllBytes(FArquivoKEY,KEY);
  end;
end;

destructor TSicrediAPI.Destroy;
begin
  if (FArquivoCRT<>'') and FileExists(FArquivoCRT) then DeleteFile(FArquivoCRT);
  if (FArquivoKEY<>'') and FileExists(FArquivoKEY) then DeleteFile(FArquivoKEY);
  inherited;
end;

function TSicrediAPI.CriarHTTP: TIdHTTP;
var SSL: TIdSSLIOHandlerSocketOpenSSL;
begin
  Result:=TIdHTTP.Create(nil);
  SSL:=TIdSSLIOHandlerSocketOpenSSL.Create(Result); //liberado junto com o TIdHTTP.
  SSL.SSLOptions.Method:=sslvTLSv1_2;
  SSL.SSLOptions.SSLVersions:=[sslvTLSv1_2];
  SSL.SSLOptions.Mode:=sslmClient;
  SSL.SSLOptions.VerifyMode:=[];
  if FArquivoCRT<>'' then
  begin
    SSL.SSLOptions.CertFile:=FArquivoCRT;
    SSL.SSLOptions.KeyFile:=FArquivoKEY;
  end;
  Result.IOHandler:=SSL;
  //erro HTTP nao vira excecao: o corpo traz a mensagem do banco.
  Result.HTTPOptions:=Result.HTTPOptions+[hoNoProtocolErrorException, hoWantProtocolErrorContent];
  Result.ConnectTimeout:=15000;
  Result.ReadTimeout:=60000;
  Result.Request.UserAgent:='Phill';
end;

function TSicrediAPI.Token: String;
//grant_type=password com o usuario (beneficiario + cooperativa) e o codigo de acesso gerado no internet banking,
//mais os cabecalhos x-api-key e context=COBRANCA (GerarTokenAutenticacao do ACBr).
var
  Item: TTokenSicredi;
  HTTP: TIdHTTP;
  Params: TStringList;
  Resposta: TStringStream;
  JSON: TJSONValue;
  Expira: Integer;
  Chave: String;
begin
  Chave:=FCooperativa+'|'+FBeneficiario+'|'+FUsuario;
  TokensLock.Enter;
  try
    if Tokens.TryGetValue(Chave,Item) and (Item.Validade>Now) then
    Exit(Item.Token);
  finally
    TokensLock.Leave;
  end;

  HTTP:=CriarHTTP;
  Params:=TStringList.Create;
  Resposta:=TStringStream.Create('',TEncoding.UTF8);
  try
    Params.Add('username='+FUsuario);
    Params.Add('password='+FSenha);
    Params.Add('scope='+Escopo);
    Params.Add('grant_type=password');
    HTTP.Request.ContentType:='application/x-www-form-urlencoded';
    HTTP.Request.CustomHeaders.Values['x-api-key']:=FChaveAPI;
    HTTP.Request.CustomHeaders.Values['context']:='COBRANCA';
    try
      HTTP.Post(URLToken,Params,Resposta);
    except on ex:Exception do
      raise Exception.Create('Não foi possível conectar no Sicredi. ('+ex.Message+')');
    end;
    FLog.Add('POST token -> '+HTTP.ResponseCode.ToString);
    if HTTP.ResponseCode<>200 then
    raise Exception.Create('Não foi possível obter o token do Sicredi. Confira a chave da API, o usuário e o código de acesso. '+MensagemErro(HTTP.ResponseCode,Resposta.DataString));

    Result:='';
    Expira:=300;
    JSON:=TJSONObject.ParseJSONValue(Resposta.DataString);
    try
      if JSON is TJSONObject then
      begin
        Result:=Texto(TJSONObject(JSON),'access_token');
        Expira:=StrToIntDef(Texto(TJSONObject(JSON),'expires_in'),300);
      end;
    finally
      JSON.Free;
    end;
    if Result='' then
    raise Exception.Create('O Sicredi não devolveu o token de acesso.');

    Item.Token:=Result;
    Item.Validade:=Now+(Max(Expira-60,30)/86400); //renova 1 minuto antes de vencer.
    TokensLock.Enter;
    try
      Tokens.AddOrSetValue(Chave,Item);
    finally
      TokensLock.Leave;
    end;
  finally
    Resposta.Free;
    Params.Free;
    HTTP.Free;
  end;
end;

function TSicrediAPI.Requisitar(const Metodo, Caminho, Corpo: String; out Status: Integer; Beneficiario: Boolean): String;
//cabecalhos de todas as chamadas: Authorization, x-api-key, cooperativa e posto (GerarHeader do ACBr).
//A baixa leva tambem o codigoBeneficiario.
var
  HTTP: TIdHTTP;
  Envio, Resposta: TStringStream;
  Chave: String;
begin
  Chave:=Token;
  HTTP:=CriarHTTP;
  Envio:=nil;
  Resposta:=TStringStream.Create('',TEncoding.UTF8);
  try
    HTTP.Request.Accept:='application/json';
    HTTP.Request.CustomHeaders.Values['Authorization']:='Bearer '+Chave;
    HTTP.Request.CustomHeaders.Values['x-api-key']:=FChaveAPI;
    HTTP.Request.CustomHeaders.Values['cooperativa']:=FCooperativa;
    HTTP.Request.CustomHeaders.Values['posto']:=FPosto;
    if Beneficiario then
    HTTP.Request.CustomHeaders.Values['codigoBeneficiario']:=FBeneficiario;
    if Metodo='GET' then
    HTTP.Get(URLBase+Caminho,Resposta) else
    begin
      Envio:=TStringStream.Create(Corpo,TEncoding.UTF8);
      HTTP.Request.ContentType:='application/json';
      HTTP.Request.CharSet:='utf-8';
      if Metodo='PATCH' then
      HTTP.Patch(URLBase+Caminho,Envio,Resposta) else
      HTTP.Post(URLBase+Caminho,Envio,Resposta);
    end;
    Status:=HTTP.ResponseCode;
    Result:=Resposta.DataString;

    FLog.Add(Metodo+' '+Caminho+' -> '+Status.ToString);
    if Corpo<>'' then FLog.Add('Envio: '+Corpo);
    if Length(Result)>TamanhoLog then
    FLog.Add('Retorno: '+Copy(Result,1,TamanhoLog)+'...') else
    if Result<>'' then
    FLog.Add('Retorno: '+Result);
    FLog.Add('');
  finally
    Envio.Free;
    Resposta.Free;
    HTTP.Free;
  end;
end;

function TSicrediAPI.RequisitarArquivo(const Caminho: String; out Status: Integer; out Texto: String): TBytes;
//GET que devolve um arquivo (o PDF). Em erro, o corpo vem em JSON e fica em Texto.
var
  HTTP: TIdHTTP;
  Resposta: TMemoryStream;
  Chave: String;
begin
  Chave:=Token;
  HTTP:=CriarHTTP;
  Resposta:=TMemoryStream.Create;
  try
    HTTP.Request.Accept:='application/pdf, application/json';
    HTTP.Request.CustomHeaders.Values['Authorization']:='Bearer '+Chave;
    HTTP.Request.CustomHeaders.Values['x-api-key']:=FChaveAPI;
    HTTP.Request.CustomHeaders.Values['cooperativa']:=FCooperativa;
    HTTP.Request.CustomHeaders.Values['posto']:=FPosto;
    HTTP.Get(URLBase+Caminho,Resposta);
    Status:=HTTP.ResponseCode;

    SetLength(Result,Resposta.Size);
    if Resposta.Size>0 then
    begin
      Resposta.Position:=0;
      Resposta.ReadBuffer(Result[0],Resposta.Size);
    end;
    Texto:='';
    if Status<>200 then
    Texto:=TEncoding.UTF8.GetString(Result);

    FLog.Add('GET '+Caminho+' -> '+Status.ToString+' ('+Length(Result).ToString+' bytes)');
    if Texto<>'' then FLog.Add('Retorno: '+Copy(Texto,1,TamanhoLog));
    FLog.Add('');
  finally
    Resposta.Free;
    HTTP.Free;
  end;
end;

function TSicrediAPI.AbrirBoleto(Codigo: Integer; Resultados: TJSONArray): Boolean;
begin
  Result:=False;
  FDM.TBBoletos.Close;
  FDM.TBBoletos.ParamByName('codigo').AsInteger:=Codigo;
  FDM.TBBoletos.Open;
  if FDM.TBBoletos.IsEmpty then
  begin
    Resultados.AddElement(ResultadoAPI(Codigo,0,'','','','BOLETO NÃO ENCONTRADO.',0));
    Exit;
  end;
  if FDM.TBBoletosBOL_CONTA.Value<>FConta then
  begin
    Resultados.AddElement(ResultadoBoleto(FDM,'','ESTE BOLETO É DE OUTRA CONTA.',0));
    Exit;
  end;
  Result:=True;
end;

function TSicrediAPI.NossoNumeroAPI: String;
//o BOL_NOSSONUMERO do Sicredi (PrepararBoleto) tem 9 digitos: ano (2) + byte (1) + numero (5) + DV (1).
begin
  Result:=SoDigitos(FDM.TBBoletosBOL_NOSSONUMERO.Value);
  if Length(Result)<>9 then
  raise Exception.Create('Boleto sem o nosso número do Sicredi (9 dígitos). Abra e grave o boleto no cadastro para gerar.');
end;

function TSicrediAPI.MontarBoleto: TJSONObject;
//corpo do POST /boletos com o boleto aberto na TBBoletos (dados do titulo do PngBitBtnRegistrarClick do Firenet, montados
//como o RequisicaoJson do ACBrBoletoW_Sicredi_APIV2).
var
  Pagador: TJSONObject;
  Mensagens: TJSONArray;
  I, Dias: Integer;
  Juros, Multa: Extended;
  Instrucao, Numero, Logradouro, Documento: String;

  procedure Campo(Obj: TJSONObject; const Nome, Valor: String; Tamanho: Integer);
  begin
    if Trim(Valor)<>'' then
    Obj.AddPair(Nome,Copy(Trim(Valor),1,Tamanho));
  end;

  function Valor2(V: Extended): TJSONNumber;
  begin
    Result:=TJSONNumber.Create(RoundTo(V,-2));
  end;

begin
  Result:=TJSONObject.Create;
  Result.AddPair('tipoCobranca','HIBRIDO'); //boleto com Pix (IndicadorPix do Firenet).
  Result.AddPair('codigoBeneficiario',FBeneficiario);
  //o ACBr manda DUPLICATA_MERCANTIL_INDICACAO para a especie DM e DMI, que sao as do Firenet.
  Result.AddPair('especieDocumento','DUPLICATA_MERCANTIL_INDICACAO');
  Result.AddPair('nossoNumero',NossoNumeroAPI);
  Result.AddPair('seuNumero',FDM.TBBoletosBOL_CODIGO.Value.ToString);
  Result.AddPair('dataVencimento',FormatDateTime('yyyy-mm-dd',FDM.TBBoletosBOL_DTVENCIMENTO.Value));

  //protesto automatico (dias depois do vencimento). A negativacao nao vai (no Firenet tambem nao chegava ao banco).
  if ((FDM.TBBoletosBOL_PROTESTOTIPO.Value='PROTESTAR CORRIDO') or (FDM.TBBoletosBOL_PROTESTOTIPO.Value='PROTESTAR UTEIS')) and
     (not FDM.TBBoletosBOL_DTPROTESTO.IsNull) then
  begin
    Dias:=Trunc(FDM.TBBoletosBOL_DTPROTESTO.Value-FDM.TBBoletosBOL_DTVENCIMENTO.Value);
    if Dias>0 then Result.AddPair('diasProtestoAuto',TJSONNumber.Create(Dias));
  end;

  Result.AddPair('valor',Valor2(FDM.TBBoletosBOL_VALORTOTAL.AsExtended));
  //desconto nao vai para o banco (como no Firenet).

  //juros: VALOR (por dia) ou PERCENTUAL (MENSAL ou DIARIO). Valor mensal vira diario (/30).
  Juros:=FDM.TBBoletosBOL_MORAJUROS.AsExtended;
  if Juros>0 then
  begin
    if (FDM.TBBoletosBOL_MORATIPO.Value='TAXA MENSAL') or (FDM.TBBoletosBOL_MORATIPO.Value='TAXA DIARIA') then
    begin
      Result.AddPair('tipoJuros','PERCENTUAL');
      Result.AddPair('tipoJurosPercentual',IfThen(FDM.TBBoletosBOL_MORATIPO.Value='TAXA MENSAL','MENSAL','DIARIO'));
      Result.AddPair('juros',Valor2(Juros));
    end else
    if (FDM.TBBoletosBOL_MORATIPO.Value='VALOR DIA') or (FDM.TBBoletosBOL_MORATIPO.Value='VALOR MENSAL') then
    begin
      if FDM.TBBoletosBOL_MORATIPO.Value='VALOR MENSAL' then Juros:=Juros/30;
      Result.AddPair('tipoJuros','VALOR');
      Result.AddPair('juros',Valor2(Juros));
    end;
  end;

  //multa: o Sicredi so aceita percentual. Multa em valor fixo vira o percentual equivalente sobre o valor do boleto.
  Multa:=FDM.TBBoletosBOL_MULTA.AsExtended;
  if (Multa>0) and (FDM.TBBoletosBOL_MULTATIPO.Value='VALOR FIXO') and (FDM.TBBoletosBOL_VALORTOTAL.AsExtended>0) then
  Multa:=Multa/FDM.TBBoletosBOL_VALORTOTAL.AsExtended*100;
  if (Multa>0) and ((FDM.TBBoletosBOL_MULTATIPO.Value='PERCENTUAL') or (FDM.TBBoletosBOL_MULTATIPO.Value='VALOR FIXO')) then
  Result.AddPair('multa',Valor2(Multa));

  Pagador:=TJSONObject.Create;
  if FDM.TBBoletosBOL_TIPOPESSOA.Value='J' then
  begin
    Documento:=SoDigitos(FDM.TBBoletosBOL_CNPJ.Value);
    Pagador.AddPair('tipoPessoa','PESSOA_JURIDICA');
  end else
  begin
    Documento:=SoDigitos(FDM.TBBoletosBOL_CPF.Value);
    Pagador.AddPair('tipoPessoa','PESSOA_FISICA');
  end;
  Pagador.AddPair('documento',Documento);
  Campo(Pagador,'nome',FDM.TBBoletosBOL_NOME.Value,40);
  //endereco "logradouro,numero" com ate 40 caracteres (GerarEnderecoPagador do ACBr).
  Numero:=Trim(FDM.TBBoletosBOL_NUMERO.Value);
  Logradouro:=Copy(Trim(FDM.TBBoletosBOL_ENDERECO.Value),1,40-Length(Numero)-1);
  Campo(Pagador,'endereco',Logradouro+','+Numero,40);
  Campo(Pagador,'cidade',FDM.TBBoletosBOL_CIDADE.Value,25);
  Campo(Pagador,'uf',FDM.TBBoletosBOL_ESTADO.Value,2);
  Campo(Pagador,'cep',SoDigitos(FDM.TBBoletosBOL_CEP.Value),8);
  Result.AddPair('pagador',Pagador);

  //mensagens: as instrucoes 1 a 4 (o Sicredi aceita 4 linhas de ate 80 caracteres).
  Mensagens:=TJSONArray.Create;
  for I:=1 to 4 do
  begin
    Instrucao:=Trim(FDM.TBBoletos.FieldByName('BOL_INSTRUCAO'+I.ToString).AsString);
    if Instrucao<>'' then Mensagens.Add(Copy(Instrucao,1,80));
  end;
  if Mensagens.Count>0 then
  Result.AddPair('mensagens',Mensagens) else
  Mensagens.Free;
end;

function TSicrediAPI.ConsultarDetalhe(out Detalhe: TJSONObject; out Mensagem: String): Boolean;
//GET /boletos?codigoBeneficiario&nossoNumero do boleto aberto na TBBoletos (tpConsultaDetalhe do ACBr).
//Devolve o JSON em Detalhe (o chamador libera).
var
  JSON: TJSONValue;
  Resposta: String;
  Status: Integer;
begin
  Result:=False;
  Detalhe:=nil;
  Mensagem:='';
  Resposta:=Requisitar('GET','/boletos?codigoBeneficiario='+FBeneficiario+'&nossoNumero='+NossoNumeroAPI,'',Status);
  if Status<>200 then
  begin
    Mensagem:=MensagemErro(Status,Resposta);
    Exit;
  end;
  JSON:=TJSONObject.ParseJSONValue(Resposta);
  if not (JSON is TJSONObject) then
  begin
    JSON.Free;
    Mensagem:='RETORNO INESPERADO DO SICREDI. VERIFIQUE O RETORNO DO BANCO.';
    Exit;
  end;
  Detalhe:=TJSONObject(JSON);
  Result:=True;
end;

procedure TSicrediAPI.AtualizarPeloRetorno(Codigo: Integer; Retorno: TJSONObject; const CampoPix: String);
//grava no boleto em aberto o Pix copia e cola (que no Firenet marca o boleto como registrado) e, se o banco devolveu barras
//e linha digitavel diferentes das calculadas, as do banco. O Pix vem em "qrCode" no registro e em "codigoQrCode" no detalhe.
var
  Pix, Barras, Linha: String;
begin
  Pix:=Texto(Retorno,CampoPix);
  Barras:=SoDigitos(Texto(Retorno,'codigoBarras'));
  Linha:=SoDigitos(Texto(Retorno,'linhaDigitavel'));

  if Pix<>'' then
  begin
    FDM.Query1.Close;
    FDM.Query1.SQL.Clear;
    FDM.Query1.SQL.Add('update BOLETOS set BOL_QRCODEPIX=:pix where BOL_CODIGO=:codigo and BOL_STATUS=''A''');
    FDM.Query1.ParamByName('pix').AsString:=Pix;
    FDM.Query1.ParamByName('codigo').AsInteger:=Codigo;
    FDM.Query1.ExecSQL;
  end;

  if (Length(Barras)=44) and (Length(Linha)=47) and (Barras<>SoDigitos(FDM.TBBoletosBOL_CODIGOBARRAS.Value)) then
  begin
    FDM.Query1.Close;
    FDM.Query1.SQL.Clear;
    FDM.Query1.SQL.Add('update BOLETOS set BOL_CODIGOBARRAS=:barras, BOL_LINHADIGITAVEL=:linha where BOL_CODIGO=:codigo and BOL_STATUS=''A''');
    FDM.Query1.ParamByName('barras').AsString:=Barras;
    FDM.Query1.ParamByName('linha').AsString:=FormatarLinhaDigitavel(Linha);
    FDM.Query1.ParamByName('codigo').AsInteger:=Codigo;
    FDM.Query1.ExecSQL;
    FLog.Add('Boleto '+Codigo.ToString+': código de barras e linha digitável atualizados com os do banco.');
    FLog.Add('');
  end;
end;

procedure TSicrediAPI.Registrar(Codigo: Integer; Resultados: TJSONArray);
//PngBitBtnRegistrarClick do Firenet para o Sicredi. O nosso numero vai junto; o banco devolve barras, linha digitavel e Pix.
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
    if FDM.TBBoletosBOL_QRCODEPIX.Value<>'' then
    begin
      Resultados.AddElement(ResultadoBoleto(FDM,'','BOLETO JÁ REGISTRADO.',0));
      Exit;
    end;

    Corpo:=MontarBoleto;
    try
      Resposta:=Requisitar('POST','/boletos',Corpo.ToJSON,Status);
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
      if JSON is TJSONObject then
      AtualizarPeloRetorno(Codigo,TJSONObject(JSON),'qrCode');
    finally
      JSON.Free;
    end;

    AbrirBoleto(Codigo,Resultados);
    if FDM.TBBoletosBOL_QRCODEPIX.Value<>'' then
    Resultados.AddElement(ResultadoBoleto(FDM,'EM CARTEIRA','BOLETO REGISTRADO COM SUCESSO.',0)) else
    Resultados.AddElement(ResultadoBoleto(FDM,'EM CARTEIRA','BOLETO REGISTRADO, MAS O BANCO NÃO DEVOLVEU O PIX. USE O DETALHAR.',0));

  except on ex:Exception do
    Resultados.AddElement(ResultadoAPI(Codigo,0,'','','',UpperCase(ex.Message),0));
  end;
end;

procedure TSicrediAPI.Detalhar(Codigo: Integer; Resultados: TJSONArray);
//PngBitBtnDetalharClick do Firenet: consulta o boleto no banco e completa o Pix, se faltar.
var
  Detalhe: TJSONObject;
  Situacao, Mensagem: String;
begin
  try
    if not AbrirBoleto(Codigo,Resultados) then Exit;

    if not ConsultarDetalhe(Detalhe,Mensagem) then
    begin
      Resultados.AddElement(ResultadoBoleto(FDM,'',Mensagem,0));
      Exit;
    end;
    try
      AtualizarPeloRetorno(Codigo,Detalhe,'codigoQrCode');
      Situacao:=UpperCase(Trim(Texto(Detalhe,'situacao')));
    finally
      Detalhe.Free;
    end;

    AbrirBoleto(Codigo,Resultados);
    Mensagem:='BOLETO DETALHADO COM SUCESSO. SITUAÇÃO NO BANCO: '+Situacao+'.';
    if (FDM.TBBoletosBOL_STATUS.Value='A') and StartsText('LIQUIDADO',Situacao) then
    Mensagem:=Mensagem+' USE O CONSULTAR PAGAMENTOS PARA BAIXAR.';
    Resultados.AddElement(ResultadoBoleto(FDM,Situacao,Mensagem,0));

  except on ex:Exception do
    Resultados.AddElement(ResultadoAPI(Codigo,0,'','','',UpperCase(ex.Message),0));
  end;
end;

procedure TSicrediAPI.Cancelar(Codigo: Integer; Resultados: TJSONArray);
//PngBitBtnCancelarClick do Firenet (tpBaixa/CancelamentoSicredi): PATCH /boletos/{nossoNumero}/baixa. Como no Firenet, o
//boleto do sistema continua como esta; o cancelamento dele e feito no cadastro de boletos.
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
    if FDM.TBBoletosBOL_QRCODEPIX.Value='' then
    begin
      Resultados.AddElement(ResultadoBoleto(FDM,'','BOLETO AINDA NÃO REGISTRADO.',0));
      Exit;
    end;

    Resposta:=Requisitar('PATCH','/boletos/'+NossoNumeroAPI+'/baixa','{}',Status,True);

    if (Status>=200) and (Status<300) then
    Resultados.AddElement(ResultadoBoleto(FDM,'BAIXADO','BOLETO BAIXADO NO BANCO. SE FOR O CASO, CANCELE TAMBÉM NO CADASTRO DE BOLETOS.',0)) else
    Resultados.AddElement(ResultadoBoleto(FDM,'',MensagemErro(Status,Resposta),0));

  except on ex:Exception do
    Resultados.AddElement(ResultadoAPI(Codigo,0,'','','',UpperCase(ex.Message),0));
  end;
end;

procedure TSicrediAPI.Liquidar(Codigo: Integer; Vendedor: Integer; const Apelido: String; Resultados: TJSONArray);
//PngBitBtnBaixarClick + LiquidacaoSicredi do Firenet: consulta o boleto marcado e, se estiver liquidado (LIQUIDADO REDE,
//COMPE, PIX...), baixa no sistema com a data e o valor de dadosLiquidacao.
var
  Detalhe: TJSONObject;
  Situacao, Mensagem: String;
  DataPagamento, DataBaixa: TDate;
  ValorPago: Extended;
begin
  try
    if not AbrirBoleto(Codigo,Resultados) then Exit;

    if FDM.TBBoletosBOL_QRCODEPIX.Value='' then
    begin
      Resultados.AddElement(ResultadoBoleto(FDM,'','BOLETO AINDA NÃO REGISTRADO.',0));
      Exit;
    end;

    if not ConsultarDetalhe(Detalhe,Mensagem) then
    begin
      Resultados.AddElement(ResultadoBoleto(FDM,'',Mensagem,0));
      Exit;
    end;
    try
      Situacao:=UpperCase(Trim(Texto(Detalhe,'situacao')));
      DataPagamento:=DataISO(Texto(Detalhe,'dadosLiquidacao.data'));
      if DataPagamento=0 then DataPagamento:=DataISO(Texto(Detalhe,'dataPagamento'));
      ValorPago:=Numero(Detalhe,'dadosLiquidacao.valor');
      DataBaixa:=DataISO(Texto(Detalhe,'dataBaixa'));
    finally
      Detalhe.Free;
    end;

    if StartsText('BAIXADO',Situacao) then
    begin
      Resultados.AddElement(ResultadoBoleto(FDM,Situacao,'ESTE BOLETO FOI BAIXADO NO BANCO'+IfThen(DataBaixa>0,' NO DIA '+DateToStr(DataBaixa),'')+'.',
        FDM.TBBoletosBOL_VALORPAGO.AsExtended));
      Exit;
    end;
    if not StartsText('LIQUIDADO',Situacao) then
    begin
      Resultados.AddElement(ResultadoBoleto(FDM,Situacao,'ESTE BOLETO AINDA NÃO FOI PAGO. ('+Situacao+')',0));
      Exit;
    end;

    if FDM.TBBoletosBOL_STATUS.Value<>'A' then
    begin
      Resultados.AddElement(ResultadoBoleto(FDM,Situacao,'BOLETO JÁ ESTÁ BAIXADO OU CANCELADO NO SISTEMA.',FDM.TBBoletosBOL_VALORPAGO.AsExtended));
      Exit;
    end;

    if DataPagamento=0 then DataPagamento:=Date;
    try
      //valor pago zero (nao veio na consulta) = valor total do boleto (BaixarBoleto).
      BaixarBoleto(FDM,Codigo,DataPagamento,ValorPago,Vendedor,Apelido);
      AbrirBoleto(Codigo,Resultados);
      Resultados.AddElement(ResultadoBoleto(FDM,Situacao,'BOLETO BAIXADO COM SUCESSO.',FDM.TBBoletosBOL_VALORPAGO.AsExtended));
    except on ex:Exception do
      Resultados.AddElement(ResultadoBoleto(FDM,Situacao,'BOLETO PAGO NO BANCO, MAS NÃO FOI BAIXADO: '+UpperCase(ex.Message),ValorPago));
    end;

  except on ex:Exception do
    Resultados.AddElement(ResultadoAPI(Codigo,0,'','','',UpperCase(ex.Message),0));
  end;
end;

function TSicrediAPI.PDF(Codigo: Integer): String;
//PDF do boleto gerado pelo banco (GET /boletos/pdf?linhaDigitavel=..., devolve o arquivo), em base64.
var
  Lixo: TJSONArray;
  Arquivo: TBytes;
  Erro: String;
  Status: Integer;
  Base64: TBase64Encoding;
begin
  Lixo:=TJSONArray.Create;
  try
    if not AbrirBoleto(Codigo,Lixo) then
    raise Exception.Create(Texto(TJSONObject(Lixo.Items[0]),'MENSAGEM'));
  finally
    Lixo.Free;
  end;
  if FDM.TBBoletosBOL_QRCODEPIX.Value='' then
  raise Exception.Create('Boleto ainda não registrado no banco.');
  if Length(SoDigitos(FDM.TBBoletosBOL_LINHADIGITAVEL.Value))<>47 then
  raise Exception.Create('Boleto sem a linha digitável.');

  Arquivo:=RequisitarArquivo('/boletos/pdf?linhaDigitavel='+SoDigitos(FDM.TBBoletosBOL_LINHADIGITAVEL.Value),Status,Erro);
  if Status<>200 then
  raise Exception.Create(MensagemErro(Status,Erro));
  if Length(Arquivo)=0 then
  raise Exception.Create('O banco não devolveu o PDF do boleto.');

  Base64:=TBase64Encoding.Create(0); //sem quebra de linha.
  try
    Result:=Base64.EncodeBytesToString(Arquivo);
  finally
    Base64.Free;
  end;
end;

initialization
  Tokens:=TDictionary<String,TTokenSicredi>.Create;
  TokensLock:=TCriticalSection.Create;

finalization
  FreeAndNil(Tokens);
  FreeAndNil(TokensLock);

end.
