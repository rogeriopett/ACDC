//Atualizacoes:
//2026.12.01 - Criada: base comum das APIs de boleto sem o ACBr (Santander, Itau, Bradesco e C6): dados da conta, certificado
//             (CON_CERTIFICADOCRT/CON_CERTIFICADOKEY em arquivos temporarios so durante a requisicao), token client_credentials
//             em cache, chamada HTTP (Indy + OpenSSL, com mTLS), gravacao do retorno do banco no boleto e baixa do boleto pago.
//             Cada banco e uma classe filha (TBancoAPI) na sua unit.
unit BoletosAPIBase;

interface

uses System.SysUtils, System.Classes, System.JSON, IdHTTP, DataModFirenet;

type
  TBancoAPI = class
  protected
    FDM: TDMFirenet;
    FConta, FBanco: Integer;
    FNomeBanco: String;
    FLog: TStrings;
    FArquivoCRT, FArquivoKEY: String;
    //dados da conta (CONTAS).
    FClientID, FClientSecret, FKeyUser, FConvenio, FAgencia, FContaCorrente, FContaDigito, FCedente, FCedenteDigito,
    FCedenteDoc, FChavePix, FChavePixTipo: String;
    FModalidade: Integer;
    FHeaders: TStringList; //cabecalhos de toda chamada a API (alem do Authorization).
    function CriarHTTP: TIdHTTP;
    function TokenClientCredentials(const URLToken, Escopo: String): String;
    function Requisitar(const Metodo, URL, Corpo, Token: String; out Status: Integer): String;
    function AbrirBoleto(Codigo: Integer; Resultados: TJSONArray): Boolean;
    function Registrado: Boolean;
    procedure GravarRetorno(Codigo: Integer; const Solicitacao, Barras, Linha, Pix: String);
    procedure BaixarPago(Codigo: Integer; const Situacao: String; DataPagamento: TDate; ValorPago: Extended; Vendedor: Integer;
      const Apelido: String; Resultados: TJSONArray);
    function MensagemErro(Status: Integer; const Resposta: String): String; virtual;
  public
    constructor Create(DM: TDMFirenet; Conta, Banco: Integer; const NomeBanco: String; CertificadoObrigatorio: Boolean; Log: TStrings);
    destructor Destroy; override;
    procedure Registrar(Codigo: Integer; Resultados: TJSONArray); virtual; abstract;
    procedure Detalhar(Codigo: Integer; Resultados: TJSONArray); virtual; abstract;
    procedure Cancelar(Codigo: Integer; Resultados: TJSONArray); virtual; abstract;
    procedure Liquidar(Codigo: Integer; Vendedor: Integer; const Apelido: String; Resultados: TJSONArray); virtual; abstract;
  end;

//leitura de JSON tolerante a null/ausente. Caminho com pontos (ex.: 'bankSlipData.barCode').
function JTexto(Obj: TJSONObject; const Caminho: String): String;
function JNumero(Obj: TJSONObject; const Caminho: String): Extended;
function JObjeto(Obj: TJSONObject; const Caminho: String): TJSONObject;
function JLista(Obj: TJSONObject; const Caminho: String): TJSONArray;
function JPrimeiro(V: TJSONValue): TJSONObject; //o proprio objeto ou o primeiro de uma lista.
function JData(const Valor: String): TDate;     //aaaa-mm-dd (com ou sem hora). Invalida = 0.
function Valor2(V: Extended): TJSONNumber;
function TextoAPI(const Valor: String; Tamanho: Integer): String; //sem espacos sobrando, cortado no tamanho.

implementation
uses System.IOUtils, System.Math, System.StrUtils, System.SyncObjs, System.Generics.Collections, IdSSLOpenSSL, BoletosComum;

const
  TamanhoLog=4000;

type
  TTokenAPI=record
    Token: String;
    Validade: TDateTime;
  end;

var
  //token guardado por endereco + client_id ate perto de vencer.
  Tokens: TDictionary<String,TTokenAPI>;
  TokensLock: TCriticalSection;

function JValor(Obj: TJSONObject; const Caminho: String): TJSONValue;
begin
  Result:=nil;
  if Assigned(Obj) then Result:=Obj.FindValue(Caminho);
end;

function JTexto(Obj: TJSONObject; const Caminho: String): String;
var V: TJSONValue;
begin
  Result:='';
  V:=JValor(Obj,Caminho);
  if Assigned(V) and not (V is TJSONNull) and not (V is TJSONObject) and not (V is TJSONArray) then
  Result:=V.Value;
end;

function JNumero(Obj: TJSONObject; const Caminho: String): Extended;
//numero ou texto: "10.50" ou, no formato brasileiro, "1.234,56".
var
  V: TJSONValue;
  S: String;
begin
  Result:=0;
  V:=JValor(Obj,Caminho);
  if V is TJSONNumber then Result:=TJSONNumber(V).AsDouble else
  if V is TJSONString then
  begin
    S:=Trim(V.Value);
    if Pos(',',S)>0 then S:=StringReplace(StringReplace(S,'.','',[rfReplaceAll]),',','.',[]);
    Result:=StrToFloatDef(S,0,TFormatSettings.Invariant);
  end;
end;

function JObjeto(Obj: TJSONObject; const Caminho: String): TJSONObject;
var V: TJSONValue;
begin
  Result:=nil;
  V:=JValor(Obj,Caminho);
  if V is TJSONObject then Result:=TJSONObject(V) else
  if (V is TJSONArray) and (TJSONArray(V).Count>0) and (TJSONArray(V).Items[0] is TJSONObject) then
  Result:=TJSONObject(TJSONArray(V).Items[0]);
end;

function JLista(Obj: TJSONObject; const Caminho: String): TJSONArray;
var V: TJSONValue;
begin
  Result:=nil;
  V:=JValor(Obj,Caminho);
  if V is TJSONArray then Result:=TJSONArray(V);
end;

function JPrimeiro(V: TJSONValue): TJSONObject;
begin
  Result:=nil;
  if V is TJSONObject then Result:=TJSONObject(V) else
  if (V is TJSONArray) and (TJSONArray(V).Count>0) and (TJSONArray(V).Items[0] is TJSONObject) then
  Result:=TJSONObject(TJSONArray(V).Items[0]);
end;

function JData(const Valor: String): TDate;
var D: TDateTime;
begin
  Result:=0;
  if (Valor='') or StartsText('0001',Valor) then Exit;
  if TryEncodeDate(StrToIntDef(Copy(Valor,1,4),0),StrToIntDef(Copy(Valor,6,2),0),StrToIntDef(Copy(Valor,9,2),0),D) then
  Result:=D;
end;

function Valor2(V: Extended): TJSONNumber;
begin
  Result:=TJSONNumber.Create(RoundTo(V,-2));
end;

function TextoAPI(const Valor: String; Tamanho: Integer): String;
begin
  Result:=Copy(Trim(Valor),1,Tamanho);
end;

{ TBancoAPI }

constructor TBancoAPI.Create(DM: TDMFirenet; Conta, Banco: Integer; const NomeBanco: String; CertificadoObrigatorio: Boolean; Log: TStrings);
//le os dados da conta e grava o certificado e a chave em arquivos temporarios (o OpenSSL do Indy le de arquivo).
var
  Base, SQL: String;
  CRT, KEY: TBytes;
  TemColunas: Boolean;
begin
  inherited Create;
  FDM:=DM;
  FConta:=Conta;
  FBanco:=Banco;
  FNomeBanco:=NomeBanco;
  FLog:=Log;
  FHeaders:=TStringList.Create;

  TemColunas:=ColunasCertificadoAPI(FDM);
  if CertificadoObrigatorio and not TemColunas then
  raise Exception.Create('A base desta empresa ainda não tem os campos do certificado da API (CON_CERTIFICADOCRT e CON_CERTIFICADOKEY). Atualize o Firenet.');

  SQL:='select CON_BANCO, CON_CLIENTID, CON_CLIENTSECRET, CON_KEYUSER, CON_CONVENIO, CON_AGENCIA, CON_CONTA, CON_CONTADIGITO, '+
       'CON_CEDENTE, CON_CEDENTEDIGITO, CON_CEDENTEDOC, CON_MODALIDADE, CON_CHAVEPIX, CON_CHAVEPIXTIPO';
  if TemColunas then SQL:=SQL+', CON_CERTIFICADOCRT, CON_CERTIFICADOKEY';
  FDM.Query1.Close;
  FDM.Query1.SQL.Clear;
  FDM.Query1.SQL.Add(SQL+' from CONTAS where CON_CODIGO=:codigo');
  FDM.Query1.ParamByName('codigo').AsInteger:=Conta;
  FDM.Query1.Open;
  if FDM.Query1.IsEmpty then
  raise Exception.Create('Conta não encontrada.');
  if FDM.Query1.FieldByName('CON_BANCO').AsInteger<>Banco then
  raise Exception.Create('Esta conta não é do '+NomeBanco+'.');

  FClientID:=Trim(FDM.Query1.FieldByName('CON_CLIENTID').AsString);
  FClientSecret:=Trim(FDM.Query1.FieldByName('CON_CLIENTSECRET').AsString);
  FKeyUser:=Trim(FDM.Query1.FieldByName('CON_KEYUSER').AsString);
  FConvenio:=Trim(FDM.Query1.FieldByName('CON_CONVENIO').AsString);
  FAgencia:=SoDigitos(FDM.Query1.FieldByName('CON_AGENCIA').AsString);
  FContaCorrente:=SoDigitos(FDM.Query1.FieldByName('CON_CONTA').AsString);
  FContaDigito:=SoDigitos(FDM.Query1.FieldByName('CON_CONTADIGITO').AsString);
  FCedente:=SoDigitos(FDM.Query1.FieldByName('CON_CEDENTE').AsString);
  FCedenteDigito:=SoDigitos(FDM.Query1.FieldByName('CON_CEDENTEDIGITO').AsString);
  FCedenteDoc:=SoDigitos(FDM.Query1.FieldByName('CON_CEDENTEDOC').AsString);
  FModalidade:=FDM.Query1.FieldByName('CON_MODALIDADE').AsInteger;
  FChavePix:=Trim(FDM.Query1.FieldByName('CON_CHAVEPIX').AsString);
  FChavePixTipo:=UpperCase(Trim(FDM.Query1.FieldByName('CON_CHAVEPIXTIPO').AsString));
  if TemColunas then
  begin
    CRT:=FDM.Query1.FieldByName('CON_CERTIFICADOCRT').AsBytes;
    KEY:=FDM.Query1.FieldByName('CON_CERTIFICADOKEY').AsBytes;
  end;
  FDM.Query1.Close;

  if (FClientID='') or (FClientSecret='') then
  raise Exception.Create('Informe o Client ID e o Client Secret da API do '+NomeBanco+' no cadastro da conta.');
  if CertificadoObrigatorio and ((Length(CRT)=0) or (Length(KEY)=0)) then
  raise Exception.Create('Envie o certificado da API do '+NomeBanco+' (PEM: .crt/.pem e .key) pelo botão Certificado API do cadastro da conta.');

  if (Length(CRT)>0) and (Length(KEY)>0) then
  begin
    Base:=TPath.Combine(TPath.GetTempPath,'phill_api_'+TGUID.NewGuid.ToString.Replace('{','').Replace('}',''));
    FArquivoCRT:=Base+'.crt';
    FArquivoKEY:=Base+'.key';
    TFile.WriteAllBytes(FArquivoCRT,CRT);
    TFile.WriteAllBytes(FArquivoKEY,KEY);
  end;
end;

destructor TBancoAPI.Destroy;
begin
  if (FArquivoCRT<>'') and FileExists(FArquivoCRT) then DeleteFile(FArquivoCRT);
  if (FArquivoKEY<>'') and FileExists(FArquivoKEY) then DeleteFile(FArquivoKEY);
  FHeaders.Free;
  inherited;
end;

function TBancoAPI.CriarHTTP: TIdHTTP;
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

function TBancoAPI.TokenClientCredentials(const URLToken, Escopo: String): String;
//POST form grant_type=client_credentials com client_id e client_secret no corpo (Santander, Itau, Bradesco e C6).
var
  Item: TTokenAPI;
  HTTP: TIdHTTP;
  Params: TStringList;
  Resposta: TStringStream;
  JSON: TJSONValue;
  Expira: Integer;
  Chave: String;
begin
  Chave:=URLToken+'|'+FClientID;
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
    Params.Add('grant_type=client_credentials');
    Params.Add('client_id='+FClientID);
    Params.Add('client_secret='+FClientSecret);
    if Escopo<>'' then Params.Add('scope='+Escopo);
    HTTP.Request.ContentType:='application/x-www-form-urlencoded';
    HTTP.Request.Accept:='application/json';
    try
      HTTP.Post(URLToken,Params,Resposta);
    except on ex:Exception do
      raise Exception.Create('Não foi possível conectar no '+FNomeBanco+'. Confira o certificado da conta. ('+ex.Message+')');
    end;
    FLog.Add('POST token -> '+HTTP.ResponseCode.ToString);
    if HTTP.ResponseCode<>200 then
    raise Exception.Create('Não foi possível obter o token do '+FNomeBanco+'. Confira o Client ID, o Client Secret e o certificado. '+
      MensagemErro(HTTP.ResponseCode,Resposta.DataString));

    Result:='';
    Expira:=300;
    JSON:=TJSONObject.ParseJSONValue(Resposta.DataString);
    try
      if JSON is TJSONObject then
      begin
        Result:=JTexto(TJSONObject(JSON),'access_token');
        Expira:=StrToIntDef(JTexto(TJSONObject(JSON),'expires_in'),300);
      end;
    finally
      JSON.Free;
    end;
    if Result='' then
    raise Exception.Create('O '+FNomeBanco+' não devolveu o token de acesso.');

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

function TBancoAPI.Requisitar(const Metodo, URL, Corpo, Token: String; out Status: Integer): String;
//GET, POST, PUT ou PATCH com JSON. Cabecalhos: Authorization (Bearer) e os de FHeaders. O log mostra o caminho sem o host.
var
  HTTP: TIdHTTP;
  Envio, Resposta: TStringStream;
  I, P: Integer;
  Caminho: String;
begin
  HTTP:=CriarHTTP;
  Envio:=nil;
  Resposta:=TStringStream.Create('',TEncoding.UTF8);
  try
    HTTP.Request.Accept:='application/json';
    if Token<>'' then HTTP.Request.CustomHeaders.Values['Authorization']:='Bearer '+Token;
    for I:=0 to FHeaders.Count-1 do
    HTTP.Request.CustomHeaders.Values[FHeaders.Names[I]]:=FHeaders.ValueFromIndex[I];
    if Metodo='GET' then
    HTTP.Get(URL,Resposta) else
    begin
      Envio:=TStringStream.Create(Corpo,TEncoding.UTF8);
      HTTP.Request.ContentType:='application/json';
      HTTP.Request.CharSet:='utf-8';
      if Metodo='PATCH' then HTTP.Patch(URL,Envio,Resposta) else
      if Metodo='PUT'   then HTTP.Put(URL,Envio,Resposta) else
      HTTP.Post(URL,Envio,Resposta);
    end;
    Status:=HTTP.ResponseCode;
    Result:=Resposta.DataString;

    Caminho:=URL;
    P:=Pos('//',Caminho);
    if P>0 then
    begin
      Caminho:=Copy(Caminho,P+2,Length(Caminho));
      P:=Pos('/',Caminho);
      if P>0 then Caminho:=Copy(Caminho,P,Length(Caminho));
    end;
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

function TBancoAPI.MensagemErro(Status: Integer; const Resposta: String): String;
//mensagem generica: procura os campos de erro mais comuns; cada banco pode trocar.
var
  JSON: TJSONValue;
  Obj: TJSONObject;
  Lista: TJSONArray;
  Item: TJSONValue;
  Chaves: TArray<String>;
  C, M: String;
begin
  Result:='';
  JSON:=TJSONObject.ParseJSONValue(Resposta);
  try
    Obj:=JPrimeiro(JSON);
    if Assigned(Obj) then
    begin
      Chaves:=['mensagem','message','_message','title','detail','error_description','descricao'];
      for C in Chaves do
      begin
        M:=JTexto(Obj,C);
        if (M<>'') and (Pos(M,Result)=0) then Result:=Trim(Result+' '+M);
      end;
      Chaves:=['erros','errors','_errors','campos','details','violacoes'];
      for C in Chaves do
      begin
        Lista:=JLista(Obj,C);
        if Assigned(Lista) then
        for Item in Lista do
        if Item is TJSONObject then
        begin
          M:=JTexto(TJSONObject(Item),'mensagem');
          if M='' then M:=JTexto(TJSONObject(Item),'message');
          if M='' then M:=JTexto(TJSONObject(Item),'_message');
          if M='' then M:=JTexto(TJSONObject(Item),'value');
          if JTexto(TJSONObject(Item),'_field')<>'' then M:=JTexto(TJSONObject(Item),'_field')+': '+M;
          if JTexto(TJSONObject(Item),'campo')<>'' then M:=JTexto(TJSONObject(Item),'campo')+': '+M;
          if M<>'' then Result:=Trim(Result+' '+M+'.');
        end;
      end;
    end;
  finally
    JSON.Free;
  end;
  if Result='' then Result:=Copy(Resposta,1,300);
  Result:='ERRO '+Status.ToString+' DO '+UpperCase(FNomeBanco)+'. '+Trim(Result);
end;

function TBancoAPI.AbrirBoleto(Codigo: Integer; Resultados: TJSONArray): Boolean;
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

function TBancoAPI.Registrado: Boolean;
//registrado na API: tem o identificador do banco (BOL_CODIGOSOLICITACAO) ou o Pix.
begin
  Result:=(FDM.TBBoletosBOL_CODIGOSOLICITACAO.Value<>'') or (FDM.TBBoletosBOL_QRCODEPIX.Value<>'');
end;

procedure TBancoAPI.GravarRetorno(Codigo: Integer; const Solicitacao, Barras, Linha, Pix: String);
//grava no boleto em aberto o que o banco devolveu: o identificador (marca o boleto como registrado na API), barras e linha
//digitavel (so se vierem completas e diferentes das calculadas) e o Pix.
var B, L: String;
begin
  if Solicitacao<>'' then
  begin
    FDM.Query1.Close;
    FDM.Query1.SQL.Clear;
    FDM.Query1.SQL.Add('update BOLETOS set BOL_CODIGOSOLICITACAO=:solicitacao where BOL_CODIGO=:codigo and BOL_STATUS=''A''');
    FDM.Query1.ParamByName('solicitacao').AsString:=Copy(Solicitacao,1,FDM.TBBoletosBOL_CODIGOSOLICITACAO.Size);
    FDM.Query1.ParamByName('codigo').AsInteger:=Codigo;
    FDM.Query1.ExecSQL;
  end;

  B:=SoDigitos(Barras);
  L:=SoDigitos(Linha);
  if (Length(B)=44) and (Length(L)=47) and (B<>SoDigitos(FDM.TBBoletosBOL_CODIGOBARRAS.Value)) then
  begin
    FDM.Query1.Close;
    FDM.Query1.SQL.Clear;
    FDM.Query1.SQL.Add('update BOLETOS set BOL_CODIGOBARRAS=:barras, BOL_LINHADIGITAVEL=:linha where BOL_CODIGO=:codigo and BOL_STATUS=''A''');
    FDM.Query1.ParamByName('barras').AsString:=B;
    FDM.Query1.ParamByName('linha').AsString:=FormatarLinhaDigitavel(L);
    FDM.Query1.ParamByName('codigo').AsInteger:=Codigo;
    FDM.Query1.ExecSQL;
    FLog.Add('Boleto '+Codigo.ToString+': código de barras e linha digitável atualizados com os do banco.');
    FLog.Add('');
  end;

  if Pix<>'' then
  begin
    FDM.Query1.Close;
    FDM.Query1.SQL.Clear;
    FDM.Query1.SQL.Add('update BOLETOS set BOL_QRCODEPIX=:pix where BOL_CODIGO=:codigo and BOL_STATUS=''A''');
    FDM.Query1.ParamByName('pix').AsString:=Pix;
    FDM.Query1.ParamByName('codigo').AsInteger:=Codigo;
    FDM.Query1.ExecSQL;
  end;
end;

procedure TBancoAPI.BaixarPago(Codigo: Integer; const Situacao: String; DataPagamento: TDate; ValorPago: Extended; Vendedor: Integer;
  const Apelido: String; Resultados: TJSONArray);
//boleto pago no banco: baixa no sistema (BaixarBoleto) com a data e o valor do pagamento. Valor zero = valor total do boleto.
begin
  if FDM.TBBoletosBOL_STATUS.Value<>'A' then
  begin
    Resultados.AddElement(ResultadoBoleto(FDM,Situacao,'BOLETO JÁ ESTÁ BAIXADO OU CANCELADO NO SISTEMA.',FDM.TBBoletosBOL_VALORPAGO.AsExtended));
    Exit;
  end;
  if DataPagamento=0 then DataPagamento:=Date;
  try
    BaixarBoleto(FDM,Codigo,DataPagamento,ValorPago,Vendedor,Apelido);
    AbrirBoleto(Codigo,Resultados);
    Resultados.AddElement(ResultadoBoleto(FDM,Situacao,'BOLETO BAIXADO COM SUCESSO.',FDM.TBBoletosBOL_VALORPAGO.AsExtended));
  except on ex:Exception do
    Resultados.AddElement(ResultadoBoleto(FDM,Situacao,'BOLETO PAGO NO BANCO, MAS NÃO FOI BAIXADO: '+UpperCase(ex.Message),ValorPago));
  end;
end;

initialization
  Tokens:=TDictionary<String,TTokenAPI>.Create;
  TokensLock:=TCriticalSection.Create;

finalization
  FreeAndNil(Tokens);
  FreeAndNil(TokensLock);

end.
