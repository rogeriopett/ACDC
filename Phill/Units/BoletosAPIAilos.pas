//Atualizacoes:
//2026.12.01 - Criada: API de Cobranca Bancaria da Ailos (085 - Viacredi e demais cooperativas) sem o ACBr (o ACBr nao tem).
//             Endpoints e fluxo tirados da colecao Postman "API de Cobranca - Ailos" e do cliente do projeto MasterSat (GitHub),
//             feitos a partir do manual da Ailos. Autenticacao em dois niveis:
//             1) token da aplicacao: client_credentials com Basic (consumer key/secret = CON_CLIENTID/CON_CLIENTSECRET);
//             2) token do cooperado (x-ailos-authentication): o usuario faz login no site da Ailos (botao Autorizar Ailos) e a
//                Ailos chama o callback publico do Phill (/ailos/callback) com o token. Ele vale 30 minutos e so pode ser
//                renovado antes de vencer: fica em memoria e uma thread renova as sessoes a cada poucos minutos.
//             A Ailos nao tem baixa/cancelamento nem PDF pela API: registrar, detalhar e liquidar (consulta de cada boleto).
//##############################################################################
// Notas para os testes:                                                     //
//  - Conta: CON_CLIENTID/CON_CLIENTSECRET (consumer key/secret), CON_KEYUSER //
//    = ailosApiKeyDeveloper, CON_CONVENIO = convenio de cobranca. Ambiente   //
//    no Parametros.ini, secao [AILOS] (AMBIENTE=PRODUCAO|HOMOLOGACAO, HOST=).//
//  - O callback (URL_SITE + api/ailos/callback) precisa estar acessivel pela //
//    internet. Conferir o formato que a Ailos chama (GET ou POST, nomes      //
//    state/code).                                                            //
//  - Conferir os codigos: multa/juros (1, 2, 3), especie (2, 3) e            //
//    formaEmissao (2).                                                       //
//  - Reiniciar o Phill perde as sessoes: autorizar de novo.                  //
//  - O BoletosCalculos nao recalcula nosso numero/barras/linha do 085 quando //
//    o BOL_CODIGOSOLICITACAO esta preenchido (registrado pela API).          //
//##############################################################################
unit BoletosAPIAilos;

interface

uses System.SysUtils, System.Classes, System.JSON, IdHTTP, DataModFirenet;

type
  TAilosAPI = class
  private
    FDM: TDMFirenet;
    FConta: Integer;
    FChave: String;            //empresa|conta: identifica a sessao do cooperado.
    FHost, FClientID, FClientSecret, FApiKey: String;
    FConvenio: Int64;          //CON_CONVENIO (numero do convenio de cobranca).
    FBolePix: Boolean;         //boleto com Pix: so com chave Pix aleatoria na conta (CON_CHAVEPIXTIPO).
    FLog: TStrings;
    function Requisitar(const Metodo, Caminho, Corpo: String; out Status: Integer): String;
    function AbrirBoleto(Codigo: Integer; Resultados: TJSONArray): Boolean;
    function MontarBoleto: TJSONObject;
    function Consultar(out Dados: TJSONObject; out Mensagem: String): TJSONValue;
    procedure AtualizarPeloRetorno(Codigo: Integer; Dados: TJSONObject);
  public
    constructor Create(DM: TDMFirenet; const Empresa: String; Conta: Integer; Log: TStrings);
    procedure Registrar(Codigo: Integer; Resultados: TJSONArray);
    procedure Detalhar(Codigo: Integer; Resultados: TJSONArray);
    procedure Liquidar(Codigo: Integer; Vendedor: Integer; const Apelido: String; Resultados: TJSONArray);
  end;

//autorizacao do cooperado (botao Autorizar Ailos): devolve a URL de login da Ailos.
function IniciarAutorizacaoAilos(DM: TDMFirenet; const Empresa: String; Conta: Integer; const URLCallback: String; Log: TStrings): String;
//callback publico chamado pela Ailos depois do login: guarda o token do cooperado da sessao que pediu (state).
function ReceberCallbackAilos(const State, Code: String): Boolean;
//situacao da sessao: '' sem sessao; senao a hora (hh:nn) ate quando vale.
function SessaoAilos(const Empresa: String; Conta: Integer): String;

const
  BANCO_AILOS=85;

implementation
uses System.IOUtils, System.Math, System.StrUtils, System.SyncObjs, System.Generics.Collections, System.NetEncoding,
  System.IniFiles, System.DateUtils, IdSSLOpenSSL, BoletosComum;

const
  HostProducao='https://apiendpoint.ailos.coop.br';
  HostHomologacao='https://apiendpointhml.ailos.coop.br';
  CaminhoCobranca='/ailos/cobranca/api';
  ValidadeCooperado=30;    //minutos de vida do token do cooperado.
  RenovarAntes=12;         //renova quando faltar menos que isso (minutos).
  ValidadeState=15;        //minutos para concluir o login na Ailos.
  TamanhoLog=4000;
  //indicadorSituacaoBoleto (manual v1.0): 0 = em aberto, 3 = baixado, 5 = liquidado.
  SituacaoBaixado=3;
  SituacaoLiquidado=5;

type
  TSessaoAilos=record
    Token: String;
    Validade: TDateTime;
    Host, ClientID, ClientSecret, ApiKey: String; //para a renovacao em segundo plano.
  end;

  TPedidoAilos=record
    Chave: String;
    Validade: TDateTime;
    Host, ClientID, ClientSecret, ApiKey: String;
  end;

  TTokenApp=record
    Token: String;
    Validade: TDateTime;
  end;

  TRenovadorAilos=class(TThread)
  protected
    procedure Execute; override;
  end;

var
  Lock: TCriticalSection;
  Sessoes: TDictionary<String,TSessaoAilos>;   //empresa|conta -> token do cooperado.
  Pedidos: TDictionary<String,TPedidoAilos>;   //state -> quem pediu a autorizacao.
  TokensApp: TDictionary<String,TTokenApp>;    //host|consumer key -> token da aplicacao.
  Renovador: TRenovadorAilos;

{ auxiliares }

function Texto(Obj: TJSONObject; const Caminho: String): String;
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

function DataAilos(const Valor: String): TDate;
//aaaa-mm-dd (pode vir com a hora). A Ailos usa 0001-01-01 para "sem data". Sem data = 0.
var D: TDateTime;
begin
  Result:=0;
  if (Valor='') or StartsText('0001',Valor) then Exit;
  if TryEncodeDate(StrToIntDef(Copy(Valor,1,4),0),StrToIntDef(Copy(Valor,6,2),0),StrToIntDef(Copy(Valor,9,2),0),D) then
  Result:=D;
end;

function Chave(const Empresa: String; Conta: Integer): String;
begin
  Result:=Empresa+'|'+Conta.ToString;
end;

function HostAilos: String;
//Parametros.ini, secao [AILOS]: AMBIENTE=PRODUCAO (padrao) ou HOMOLOGACAO; HOST= troca o endereco, se a Ailos mudar.
var Ini: TIniFile;
begin
  Ini:=TIniFile.Create(ExtractFilePath(ParamStr(0))+'Parametros.ini');
  try
    Result:=Trim(Ini.ReadString('AILOS','HOST',''));
    if Result='' then
    begin
      if SameText(Trim(Ini.ReadString('AILOS','AMBIENTE','PRODUCAO')),'HOMOLOGACAO') then
      Result:=HostHomologacao else
      Result:=HostProducao;
    end;
    if EndsText('/',Result) then Delete(Result,Length(Result),1);
  finally
    Ini.Free;
  end;
end;

function MensagemErro(Status: Integer; const Resposta: String): String;
//erro da Ailos: {"mensagem"|"message"|"descricao"|"detail", "codigo"} ou {"erros"|"errors":[...]}, as vezes numa lista.
var
  JSON, Item: TJSONValue;
  Obj: TJSONObject;
  Lista: TJSONValue;
  Chaves: TArray<String>;
  C: String;
begin
  Result:='';
  JSON:=TJSONObject.ParseJSONValue(Resposta);
  try
    Item:=JSON;
    if (Item is TJSONArray) and (TJSONArray(Item).Count>0) then Item:=TJSONArray(Item).Items[0];
    if Item is TJSONObject then
    begin
      Obj:=TJSONObject(Item);
      Chaves:=['mensagem','message','descricao','description','detail','error_description'];
      for C in Chaves do
      if Result='' then Result:=Texto(Obj,C);
      Lista:=Obj.FindValue('erros');
      if not (Lista is TJSONArray) then Lista:=Obj.FindValue('errors');
      if Lista is TJSONArray then
      for Item in TJSONArray(Lista) do
      if Item is TJSONObject then
      begin
        C:=Texto(TJSONObject(Item),'mensagem');
        if C='' then C:=Texto(TJSONObject(Item),'message');
        if C<>'' then Result:=Trim(Result+' '+C+'.');
      end;
      if Texto(Obj,'codigo')<>'' then Result:=Trim(Result+' ('+Texto(Obj,'codigo')+')');
    end;
  finally
    JSON.Free;
  end;
  if Result='' then Result:=Copy(Resposta,1,300);
  Result:='ERRO '+Status.ToString+' DA AILOS. '+Trim(Result);
end;

function CriarHTTP: TIdHTTP;
var SSL: TIdSSLIOHandlerSocketOpenSSL;
begin
  Result:=TIdHTTP.Create(nil);
  SSL:=TIdSSLIOHandlerSocketOpenSSL.Create(Result); //liberado junto com o TIdHTTP.
  SSL.SSLOptions.Method:=sslvTLSv1_2;
  SSL.SSLOptions.SSLVersions:=[sslvTLSv1_2];
  SSL.SSLOptions.Mode:=sslmClient;
  SSL.SSLOptions.VerifyMode:=[];
  Result.IOHandler:=SSL;
  Result.HTTPOptions:=Result.HTTPOptions+[hoNoProtocolErrorException, hoWantProtocolErrorContent];
  Result.ConnectTimeout:=15000;
  Result.ReadTimeout:=60000;
  Result.Request.UserAgent:='Phill';
end;

function TokenAplicacao(const Host, ClientID, ClientSecret: String; Renovar: Boolean; Log: TStrings): String;
//POST {host}/token, client_credentials com Basic (consumer key:consumer secret). Vale 1 hora.
var
  Item: TTokenApp;
  HTTP: TIdHTTP;
  Params: TStringList;
  Resposta: TStringStream;
  JSON: TJSONValue;
  Expira: Integer;
  Base64: TBase64Encoding;
  Basic, ChaveToken: String;
begin
  ChaveToken:=Host+'|'+ClientID;
  if not Renovar then
  begin
    Lock.Enter;
    try
      if TokensApp.TryGetValue(ChaveToken,Item) and (Item.Validade>Now) then
      Exit(Item.Token);
    finally
      Lock.Leave;
    end;
  end;

  Base64:=TBase64Encoding.Create(0);
  try
    Basic:=Base64.Encode(ClientID+':'+ClientSecret);
  finally
    Base64.Free;
  end;

  HTTP:=CriarHTTP;
  Params:=TStringList.Create;
  Resposta:=TStringStream.Create('',TEncoding.UTF8);
  try
    Params.Add('grant_type=client_credentials');
    HTTP.Request.ContentType:='application/x-www-form-urlencoded';
    HTTP.Request.Accept:='application/json';
    HTTP.Request.CustomHeaders.Values['Authorization']:='Basic '+Basic;
    try
      HTTP.Post(Host+'/token',Params,Resposta);
    except on ex:Exception do
      raise Exception.Create('Não foi possível conectar na Ailos. ('+ex.Message+')');
    end;
    if Assigned(Log) then Log.Add('POST /token -> '+HTTP.ResponseCode.ToString);
    if HTTP.ResponseCode<>200 then
    raise Exception.Create('Não foi possível obter o token da aplicação na Ailos. Confira a consumer key (Client ID) e a consumer secret (Client Secret). '+
      MensagemErro(HTTP.ResponseCode,Resposta.DataString));

    Result:='';
    Expira:=3600;
    JSON:=TJSONObject.ParseJSONValue(Resposta.DataString);
    try
      if JSON is TJSONObject then
      begin
        Result:=Texto(TJSONObject(JSON),'access_token');
        Expira:=StrToIntDef(Texto(TJSONObject(JSON),'expires_in'),3600);
      end;
    finally
      JSON.Free;
    end;
    if Result='' then
    raise Exception.Create('A Ailos não devolveu o token da aplicação.');

    Item.Token:=Result;
    Item.Validade:=Now+(Max(Expira-60,30)/86400);
    Lock.Enter;
    try
      TokensApp.AddOrSetValue(ChaveToken,Item);
    finally
      Lock.Leave;
    end;
  finally
    Resposta.Free;
    Params.Free;
    HTTP.Free;
  end;
end;

function RenovarCooperado(var Sessao: TSessaoAilos; Log: TStrings): Boolean;
//GET /ailos/identity/api/v1/autenticacao/token/refresh?code={token atual}. A Ailos devolve o token novo como string JSON,
//como objeto {access_token|code, expires_in} ou em texto puro. Token vencido nao renova: precisa autorizar de novo.
var
  HTTP: TIdHTTP;
  Resposta: TStringStream;
  JSON: TJSONValue;
  Novo, Corpo: String;
  Expira: Integer;
begin
  Result:=False;
  HTTP:=CriarHTTP;
  Resposta:=TStringStream.Create('',TEncoding.UTF8);
  try
    try
      HTTP.Request.Accept:='application/json';
      HTTP.Request.CustomHeaders.Values['Authorization']:='Bearer '+TokenAplicacao(Sessao.Host,Sessao.ClientID,Sessao.ClientSecret,False,Log);
      if Sessao.ApiKey<>'' then HTTP.Request.CustomHeaders.Values['ailosApiKeyDeveloper']:=Sessao.ApiKey;
      HTTP.Get(Sessao.Host+'/ailos/identity/api/v1/autenticacao/token/refresh?code='+TNetEncoding.URL.Encode(Sessao.Token),Resposta);
    except
      Exit;
    end;
    if Assigned(Log) then Log.Add('GET token/refresh -> '+HTTP.ResponseCode.ToString);
    if HTTP.ResponseCode>=400 then Exit;

    Corpo:=Trim(Resposta.DataString);
    Novo:='';
    Expira:=0;
    JSON:=TJSONObject.ParseJSONValue(Corpo);
    try
      if JSON is TJSONString then Novo:=TJSONString(JSON).Value else
      if JSON is TJSONObject then
      begin
        Novo:=Texto(TJSONObject(JSON),'access_token');
        if Novo='' then Novo:=Texto(TJSONObject(JSON),'code');
        Expira:=StrToIntDef(Texto(TJSONObject(JSON),'expires_in'),0);
      end else
      if not Assigned(JSON) then Novo:=Corpo;
    finally
      JSON.Free;
    end;
    if Novo='' then Exit;

    Sessao.Token:=Novo;
    if Expira>0 then
    Sessao.Validade:=Now+(Expira/86400) else
    Sessao.Validade:=IncMinute(Now,ValidadeCooperado);
    Result:=True;
  finally
    Resposta.Free;
    HTTP.Free;
  end;
end;

procedure RenovarSessoes;
//chamado pela thread: renova as sessoes perto de vencer e descarta as vencidas e os pedidos de autorizacao velhos.
var
  Lista: TArray<TPair<String,TSessaoAilos>>;
  Item: TPair<String,TSessaoAilos>;
  Sessao: TSessaoAilos;
  States: TArray<String>;
  S: String;
begin
  Lock.Enter;
  try
    Lista:=Sessoes.ToArray;
    States:=Pedidos.Keys.ToArray;
    for S in States do
    if Pedidos[S].Validade<Now then Pedidos.Remove(S);
  finally
    Lock.Leave;
  end;

  for Item in Lista do
  begin
    Sessao:=Item.Value;
    if Sessao.Validade<=Now then
    begin
      Lock.Enter;
      try
        Sessoes.Remove(Item.Key);
      finally
        Lock.Leave;
      end;
      Continue;
    end;
    if Sessao.Validade-Now>(RenovarAntes/1440) then Continue;
    try
      if RenovarCooperado(Sessao,nil) then
      begin
        Lock.Enter;
        try
          Sessoes.AddOrSetValue(Item.Key,Sessao);
        finally
          Lock.Leave;
        end;
      end;
    except
      //sem log aqui (thread): a sessao vence e o usuario autoriza de novo.
    end;
  end;
end;

{ TRenovadorAilos }

procedure TRenovadorAilos.Execute;
var I: Integer;
begin
  while not Terminated do
  begin
    for I:=1 to 120 do //2 minutos, olhando o Terminated a cada segundo.
    begin
      if Terminated then Exit;
      Sleep(1000);
    end;
    try
      RenovarSessoes;
    except
    end;
  end;
end;

{ autorizacao do cooperado }

function LerConta(DM: TDMFirenet; Conta: Integer; out ClientID, ClientSecret, ApiKey, Convenio, ChavePixTipo: String): Boolean;
begin
  DM.Query1.Close;
  DM.Query1.SQL.Clear;
  DM.Query1.SQL.Add('select CON_BANCO, CON_CLIENTID, CON_CLIENTSECRET, CON_KEYUSER, CON_CONVENIO, CON_CHAVEPIXTIPO from CONTAS where CON_CODIGO=:codigo');
  DM.Query1.ParamByName('codigo').AsInteger:=Conta;
  DM.Query1.Open;
  if DM.Query1.IsEmpty then
  raise Exception.Create('Conta não encontrada.');
  if DM.Query1.FieldByName('CON_BANCO').AsInteger<>BANCO_AILOS then
  raise Exception.Create('Esta conta não é da Ailos (085).');
  ClientID:=Trim(DM.Query1.FieldByName('CON_CLIENTID').AsString);
  ClientSecret:=Trim(DM.Query1.FieldByName('CON_CLIENTSECRET').AsString);
  ApiKey:=Trim(DM.Query1.FieldByName('CON_KEYUSER').AsString);
  Convenio:=SoDigitos(DM.Query1.FieldByName('CON_CONVENIO').AsString);
  ChavePixTipo:=Trim(DM.Query1.FieldByName('CON_CHAVEPIXTIPO').AsString);
  DM.Query1.Close;
  if (ClientID='') or (ClientSecret='') then
  raise Exception.Create('Informe a consumer key (Client ID) e a consumer secret (Client Secret) da Ailos no cadastro da conta.');
  if ApiKey='' then
  raise Exception.Create('Informe a chave do desenvolvedor da Ailos (ailosApiKeyDeveloper) no campo Key User do cadastro da conta.');
  if Convenio='' then
  raise Exception.Create('Informe o número do convênio de cobrança da Ailos no campo convênio do cadastro da conta.');
  Result:=True;
end;

function IniciarAutorizacaoAilos(DM: TDMFirenet; const Empresa: String; Conta: Integer; const URLCallback: String; Log: TStrings): String;
//POST /ailos/identity/api/v1/autenticacao/login/obter/id com {urlCallback, ailosApiKeyDeveloper, state}: a Ailos devolve o id
//(texto) e a URL de login e /ailos/identity/api/v1/login/index?id={id}. O usuario entra com cooperativa, conta e senha.
var
  ClientID, ClientSecret, ApiKey, Convenio, PixTipo, Host, State, Id: String;
  Corpo: TJSONObject;
  HTTP: TIdHTTP;
  Envio, Resposta: TStringStream;
  Pedido: TPedidoAilos;
  Tentativa: Integer;
begin
  LerConta(DM,Conta,ClientID,ClientSecret,ApiKey,Convenio,PixTipo);
  if not StartsText('https://',URLCallback) then
  raise Exception.Create('Informe a URL pública do Phill (URL_SITE, em https) no Parametros.ini: a Ailos chama o '+URLCallback+' depois do login.');

  Host:=HostAilos;
  State:=TGUID.NewGuid.ToString.Replace('{','').Replace('}','').Replace('-','')+TGUID.NewGuid.ToString.Replace('{','').Replace('}','').Replace('-','');

  Id:='';
  for Tentativa:=1 to 2 do
  begin
    Corpo:=TJSONObject.Create;
    HTTP:=CriarHTTP;
    Envio:=nil;
    Resposta:=TStringStream.Create('',TEncoding.UTF8);
    try
      Corpo.AddPair('urlCallback',URLCallback);
      Corpo.AddPair('ailosApiKeyDeveloper',ApiKey);
      Corpo.AddPair('state',State);
      Envio:=TStringStream.Create(Corpo.ToJSON,TEncoding.UTF8);
      HTTP.Request.ContentType:='application/json';
      HTTP.Request.Accept:='text/plain';
      HTTP.Request.CustomHeaders.Values['Authorization']:='Bearer '+TokenAplicacao(Host,ClientID,ClientSecret,Tentativa=2,Log);
      try
        HTTP.Post(Host+'/ailos/identity/api/v1/autenticacao/login/obter/id',Envio,Resposta);
      except on ex:Exception do
        raise Exception.Create('Não foi possível conectar na Ailos. ('+ex.Message+')');
      end;
      Log.Add('POST login/obter/id -> '+HTTP.ResponseCode.ToString);
      //token da aplicacao invalido (401/403 ou codigo 900901 do WSO2): renova e tenta de novo uma vez.
      if (Tentativa=1) and ((HTTP.ResponseCode=401) or (HTTP.ResponseCode=403) or (Pos('900901',Resposta.DataString)>0)) then Continue;
      if HTTP.ResponseCode>=400 then
      raise Exception.Create('A Ailos não liberou a autorização. Confira a chave do desenvolvedor e a URL de callback cadastradas. '+
        MensagemErro(HTTP.ResponseCode,Resposta.DataString));
      Id:=Trim(Resposta.DataString);
      if (Length(Id)>=2) and (Id[1]='"') then Id:=Copy(Id,2,Length(Id)-2);
      Break;
    finally
      Resposta.Free;
      Envio.Free;
      HTTP.Free;
      Corpo.Free;
    end;
  end;
  if Id='' then
  raise Exception.Create('A Ailos não devolveu o identificador da autorização.');

  Pedido.Chave:=Chave(Empresa,Conta);
  Pedido.Validade:=IncMinute(Now,ValidadeState);
  Pedido.Host:=Host;
  Pedido.ClientID:=ClientID;
  Pedido.ClientSecret:=ClientSecret;
  Pedido.ApiKey:=ApiKey;
  Lock.Enter;
  try
    Pedidos.AddOrSetValue(State,Pedido);
  finally
    Lock.Leave;
  end;

  Result:=Host+'/ailos/identity/api/v1/login/index?id='+TNetEncoding.URL.Encode(Id);
end;

function ReceberCallbackAilos(const State, Code: String): Boolean;
//a Ailos chama o callback com {state, code}; o code e o proprio token do cooperado. Cada state vale uma vez, por 15 minutos.
var
  Pedido: TPedidoAilos;
  Sessao: TSessaoAilos;
begin
  Result:=False;
  if (State='') or (Code='') then Exit;
  Lock.Enter;
  try
    if not Pedidos.TryGetValue(State,Pedido) then Exit;
    Pedidos.Remove(State);
    if Pedido.Validade<Now then Exit;
    Sessao.Token:=Code;
    Sessao.Validade:=IncMinute(Now,ValidadeCooperado);
    Sessao.Host:=Pedido.Host;
    Sessao.ClientID:=Pedido.ClientID;
    Sessao.ClientSecret:=Pedido.ClientSecret;
    Sessao.ApiKey:=Pedido.ApiKey;
    Sessoes.AddOrSetValue(Pedido.Chave,Sessao);
    if not Assigned(Renovador) then
    Renovador:=TRenovadorAilos.Create(False);
  finally
    Lock.Leave;
  end;
  Result:=True;
end;

function SessaoAilos(const Empresa: String; Conta: Integer): String;
var Sessao: TSessaoAilos;
begin
  Result:='';
  Lock.Enter;
  try
    if Sessoes.TryGetValue(Chave(Empresa,Conta),Sessao) and (Sessao.Validade>Now) then
    Result:=FormatDateTime('hh:nn',Sessao.Validade);
  finally
    Lock.Leave;
  end;
end;

{ TAilosAPI }

constructor TAilosAPI.Create(DM: TDMFirenet; const Empresa: String; Conta: Integer; Log: TStrings);
var
  Convenio, PixTipo: String;
  Sessao: TSessaoAilos;
  Tem: Boolean;
begin
  inherited Create;
  FDM:=DM;
  FConta:=Conta;
  FLog:=Log;
  FChave:=Chave(Empresa,Conta);
  LerConta(DM,Conta,FClientID,FClientSecret,FApiKey,Convenio,PixTipo);
  FConvenio:=StrToInt64Def(Convenio,0);
  FBolePix:=SameText(PixTipo,'ALEATORIA');
  FHost:=HostAilos;

  Lock.Enter;
  try
    Tem:=Sessoes.TryGetValue(FChave,Sessao) and (Sessao.Validade>Now);
  finally
    Lock.Leave;
  end;
  if not Tem then
  raise Exception.Create('A conta não está autorizada na Ailos, ou a autorização venceu. Use o botão Autorizar Ailos e faça o login com a cooperativa, a conta e a senha.');

  //perto de vencer: renova agora (o token vencido nao renova).
  if Sessao.Validade-Now<(RenovarAntes/1440) then
  if RenovarCooperado(Sessao,FLog) then
  begin
    Lock.Enter;
    try
      Sessoes.AddOrSetValue(FChave,Sessao);
    finally
      Lock.Leave;
    end;
  end;
end;

function TAilosAPI.Requisitar(const Metodo, Caminho, Corpo: String; out Status: Integer): String;
//cabecalhos: Authorization (token da aplicacao) e x-ailos-authentication (token do cooperado).
//Token da aplicacao recusado (401): renova e tenta de novo uma vez.
var
  HTTP: TIdHTTP;
  Envio, Resposta: TStringStream;
  Sessao: TSessaoAilos;
  Tentativa: Integer;
begin
  Result:='';
  Status:=0;
  for Tentativa:=1 to 2 do
  begin
    Lock.Enter;
    try
      if not Sessoes.TryGetValue(FChave,Sessao) then
      raise Exception.Create('A autorização da Ailos venceu. Use o botão Autorizar Ailos de novo.');
    finally
      Lock.Leave;
    end;

    HTTP:=CriarHTTP;
    Envio:=nil;
    Resposta:=TStringStream.Create('',TEncoding.UTF8);
    try
      HTTP.Request.Accept:='application/json';
      HTTP.Request.CustomHeaders.Values['Authorization']:='Bearer '+TokenAplicacao(FHost,FClientID,FClientSecret,Tentativa=2,FLog);
      HTTP.Request.CustomHeaders.Values['x-ailos-authentication']:='Bearer '+Sessao.Token;
      if Metodo='GET' then
      HTTP.Get(FHost+CaminhoCobranca+Caminho,Resposta) else
      begin
        Envio:=TStringStream.Create(Corpo,TEncoding.UTF8);
        HTTP.Request.ContentType:='application/json';
        HTTP.Request.CharSet:='utf-8';
        HTTP.Post(FHost+CaminhoCobranca+Caminho,Envio,Resposta);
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
    if (Status<>401) or (Pos('900901',Result)=0) then Break;
  end;
end;

function TAilosAPI.AbrirBoleto(Codigo: Integer; Resultados: TJSONArray): Boolean;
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

function TAilosAPI.MontarBoleto: TJSONObject;
//corpo do POST /v2/boletos/gerar/boleto/convenios/{convenio} com o boleto aberto na TBBoletos.
//O numeroDocumento e o BOL_CODIGO: e por ele que a consulta acha o boleto. O nosso numero e gerado pela Ailos.
var
  Convenio, Documento, Emissao, Pagador, Entidade, Telefone, Endereco, Vencimento, Instrucoes, Valor, Aviso, Divergente: TJSONObject;
  Mensagens: TJSONArray;
  I, Dias, TipoMulta, TipoJuros: Integer;
  Taxa, Multa: Extended;
  Instrucao, Cpf: String;

  function Txt(const Valor: String; Tamanho: Integer): String;
  begin
    Result:=Copy(UpperCase(Trim(Valor)),1,Tamanho);
  end;

  function Valor2(V: Extended): TJSONNumber;
  begin
    Result:=TJSONNumber.Create(RoundTo(V,-2));
  end;

begin
  Result:=TJSONObject.Create;

  Convenio:=TJSONObject.Create;
  Convenio.AddPair('codigoCarteiraCobranca',TJSONNumber.Create(Max(FDM.TBBoletosBOL_CARTEIRACOD.Value,1)));
  Result.AddPair('convenioCobranca',Convenio);

  //especie: 2 = DM (duplicata mercantil), 3 = DMI (por indicacao), como no Firenet.
  Documento:=TJSONObject.Create;
  Documento.AddPair('numeroDocumento',TJSONNumber.Create(FDM.TBBoletosBOL_CODIGO.Value));
  Documento.AddPair('descricaoDocumento',Txt('BOLETO '+FDM.TBBoletosBOL_CODIGO.Value.ToString,15));
  Documento.AddPair('especieDocumento',TJSONNumber.Create(System.Math.IfThen(Copy(FDM.TBBoletosBOL_ESPECIEDOC.Value,1,2)='03',3,2)));
  Result.AddPair('documento',Documento);

  Emissao:=TJSONObject.Create;
  Emissao.AddPair('formaEmissao',TJSONNumber.Create(2)); //2 = o cooperado imprime/envia o boleto.
  if FDM.TBBoletosBOL_DTCADASTRO.IsNull then
  Emissao.AddPair('dataEmissaoDocumento',FormatDateTime('yyyy-mm-dd',Date)) else
  Emissao.AddPair('dataEmissaoDocumento',FormatDateTime('yyyy-mm-dd',FDM.TBBoletosBOL_DTCADASTRO.Value));
  Result.AddPair('emissao',Emissao);

  Pagador:=TJSONObject.Create;
  Entidade:=TJSONObject.Create;
  if FDM.TBBoletosBOL_TIPOPESSOA.Value='J' then
  begin
    Cpf:=SoDigitos(FDM.TBBoletosBOL_CNPJ.Value);
    Entidade.AddPair('identificadorReceitaFederal',Cpf);
    Entidade.AddPair('tipoPessoa',TJSONNumber.Create(2));
  end else
  begin
    Cpf:=SoDigitos(FDM.TBBoletosBOL_CPF.Value);
    Entidade.AddPair('identificadorReceitaFederal',Cpf);
    Entidade.AddPair('tipoPessoa',TJSONNumber.Create(1));
  end;
  Entidade.AddPair('nome',Txt(FDM.TBBoletosBOL_NOME.Value,50));
  Pagador.AddPair('entidadeLegal',Entidade);
  Telefone:=TJSONObject.Create;
  Telefone.AddPair('ddi','');
  Telefone.AddPair('ddd','');
  Telefone.AddPair('numero','');
  Pagador.AddPair('telefone',Telefone);
  Pagador.AddPair('emails',TJSONArray.Create);
  Endereco:=TJSONObject.Create;
  Endereco.AddPair('cep',SoDigitos(FDM.TBBoletosBOL_CEP.Value));
  Endereco.AddPair('logradouro',Txt(FDM.TBBoletosBOL_ENDERECO.Value,56));
  Endereco.AddPair('numero',Txt(FDM.TBBoletosBOL_NUMERO.Value,10));
  Endereco.AddPair('complemento',Txt(FDM.TBBoletosBOL_COMPLEMENTO.Value,40));
  Endereco.AddPair('bairro',Txt(FDM.TBBoletosBOL_BAIRRO.Value,30));
  Endereco.AddPair('cidade',Txt(FDM.TBBoletosBOL_CIDADE.Value,30));
  Endereco.AddPair('uf',Txt(FDM.TBBoletosBOL_ESTADO.Value,2));
  Pagador.AddPair('endereco',Endereco);
  //mensagens ao pagador: as instrucoes 1 a 5, ate 40 caracteres cada.
  Mensagens:=TJSONArray.Create;
  for I:=1 to 5 do
  begin
    Instrucao:=Txt(FDM.TBBoletos.FieldByName('BOL_INSTRUCAO'+I.ToString).AsString,40);
    if Instrucao<>'' then Mensagens.Add(Instrucao);
  end;
  Pagador.AddPair('mensagemPagador',Mensagens);
  Result.AddPair('pagador',Pagador);

  Vencimento:=TJSONObject.Create;
  Vencimento.AddPair('dataVencimento',FormatDateTime('yyyy-mm-dd',FDM.TBBoletosBOL_DTVENCIMENTO.Value));
  Result.AddPair('vencimento',Vencimento);

  //instrucoes: tipo 1 = valor, 2 = percentual, 3 = isento. Mora: taxa diaria vira mensal (x30) e valor mensal vira diario (/30).
  //Desconto nao vai para o banco (como no Firenet).
  Instrucoes:=TJSONObject.Create;
  Instrucoes.AddPair('valorAbatimento',TJSONNumber.Create(0));
  Instrucoes.AddPair('tipoDesconto',TJSONNumber.Create(3));
  Instrucoes.AddPair('descontos',TJSONArray.Create);

  Multa:=FDM.TBBoletosBOL_MULTA.AsExtended;
  TipoMulta:=3;
  if Multa>0 then
  begin
    if FDM.TBBoletosBOL_MULTATIPO.Value='VALOR FIXO' then TipoMulta:=1 else
    if FDM.TBBoletosBOL_MULTATIPO.Value='PERCENTUAL' then TipoMulta:=2;
  end;
  if TipoMulta=3 then Multa:=0;
  Instrucoes.AddPair('tipoMulta',TJSONNumber.Create(TipoMulta));
  Instrucoes.AddPair('valorMulta',Valor2(Multa));

  Taxa:=FDM.TBBoletosBOL_MORAJUROS.AsExtended;
  TipoJuros:=3;
  if Taxa>0 then
  begin
    if (FDM.TBBoletosBOL_MORATIPO.Value='VALOR DIA') or (FDM.TBBoletosBOL_MORATIPO.Value='VALOR MENSAL') then
    begin
      TipoJuros:=1;
      if FDM.TBBoletosBOL_MORATIPO.Value='VALOR MENSAL' then Taxa:=Taxa/30;
    end else
    if (FDM.TBBoletosBOL_MORATIPO.Value='TAXA MENSAL') or (FDM.TBBoletosBOL_MORATIPO.Value='TAXA DIARIA') then
    begin
      TipoJuros:=2;
      if FDM.TBBoletosBOL_MORATIPO.Value='TAXA DIARIA' then Taxa:=Taxa*30;
    end;
  end;
  if TipoJuros=3 then Taxa:=0;
  Instrucoes.AddPair('tipoJurosMora',TJSONNumber.Create(TipoJuros));
  Instrucoes.AddPair('valorJurosMora',Valor2(Taxa));

  //protesto: dias depois do vencimento. A negativacao nao vai (no Firenet tambem nao chegava ao banco).
  Dias:=0;
  if ((FDM.TBBoletosBOL_PROTESTOTIPO.Value='PROTESTAR CORRIDO') or (FDM.TBBoletosBOL_PROTESTOTIPO.Value='PROTESTAR UTEIS')) and
     (not FDM.TBBoletosBOL_DTPROTESTO.IsNull) then
  Dias:=Max(Trunc(FDM.TBBoletosBOL_DTPROTESTO.Value-FDM.TBBoletosBOL_DTVENCIMENTO.Value),0);
  Instrucoes.AddPair('diasNegativacao',TJSONNumber.Create(0));
  Instrucoes.AddPair('diasProtesto',TJSONNumber.Create(Dias));
  Result.AddPair('instrucoes',Instrucoes);

  Valor:=TJSONObject.Create;
  Valor.AddPair('valorNominal',Valor2(FDM.TBBoletosBOL_VALORTOTAL.AsExtended));
  Result.AddPair('valorBoleto',Valor);

  Aviso:=TJSONObject.Create;
  Aviso.AddPair('enviarAvisoVencimentoSms',TJSONNumber.Create(0));
  Aviso.AddPair('enviarAvisoVencimentoSmsAntesVencimento',TJSONBool.Create(False));
  Aviso.AddPair('enviarAvisoVencimentoSmsDiaVencimento',TJSONBool.Create(False));
  Aviso.AddPair('enviarAvisoVencimentoSmsAposVencimento',TJSONBool.Create(False));
  Result.AddPair('avisoSms',Aviso);

  Divergente:=TJSONObject.Create;
  Divergente.AddPair('tipoPagamentoDivergente',TJSONNumber.Create(0));
  Divergente.AddPair('valorMinimoPagamentoDivergente',TJSONNumber.Create(0));
  Result.AddPair('pagamentoDivergente',Divergente);

  Result.AddPair('indicadorRegistroNuclea',TJSONNumber.Create(1)); //1 = registrado na Nuclea (CIP).
  //boleto com Pix: a Ailos so aceita com chave Pix aleatoria da conta vinculada a funcionalidade.
  if FBolePix then Result.AddPair('bolePix',TJSONBool.Create(True));
end;

function DadosBoleto(JSON: TJSONValue): TJSONObject;
//a resposta vem como {"boleto": {...}}, como o proprio boleto ou numa lista.
begin
  Result:=nil;
  if (JSON is TJSONArray) and (TJSONArray(JSON).Count>0) then JSON:=TJSONArray(JSON).Items[0];
  if not (JSON is TJSONObject) then Exit;
  if TJSONObject(JSON).FindValue('boleto') is TJSONObject then
  Result:=TJSONObject(TJSONObject(JSON).FindValue('boleto')) else
  Result:=TJSONObject(JSON);
end;

function PixDoBoleto(Dados: TJSONObject): String;
//o Pix copia e cola e o texto do bloco "pix" que comeca com 000201 (o nome do campo muda entre versoes).
var
  Pix: TJSONValue;
  Par: TJSONPair;
begin
  Result:='';
  Pix:=Dados.FindValue('pix');
  if not (Pix is TJSONObject) then Exit;
  for Par in TJSONObject(Pix) do
  if (Par.JsonValue is TJSONString) and StartsText('000201',Trim(Par.JsonValue.Value)) then
  Exit(Trim(Par.JsonValue.Value));
end;

function TAilosAPI.Consultar(out Dados: TJSONObject; out Mensagem: String): TJSONValue;
//GET /v2/boletos/consultar/boleto/convenios/{convenio}/{numeroDocumento = BOL_CODIGO}. Devolve o JSON (o chamador libera)
//e, em Dados, o boleto dentro dele.
var
  Resposta: String;
  Status: Integer;
begin
  Result:=nil;
  Dados:=nil;
  Mensagem:='';
  Resposta:=Requisitar('GET','/v2/boletos/consultar/boleto/convenios/'+FConvenio.ToString+'/'+FDM.TBBoletosBOL_CODIGO.Value.ToString,'',Status);
  if (Status=404) or (Status=204) then
  begin
    Mensagem:='BOLETO NÃO ENCONTRADO NA AILOS.';
    Exit;
  end;
  if Status<>200 then
  begin
    Mensagem:=MensagemErro(Status,Resposta);
    Exit;
  end;
  Result:=TJSONObject.ParseJSONValue(Resposta);
  Dados:=DadosBoleto(Result);
  if not Assigned(Dados) then
  begin
    FreeAndNil(Result);
    Mensagem:='RETORNO INESPERADO DA AILOS. VERIFIQUE O RETORNO DO BANCO.';
  end;
end;

procedure TAilosAPI.AtualizarPeloRetorno(Codigo: Integer; Dados: TJSONObject);
//grava no boleto em aberto o que a Ailos gerou: nosso numero (tambem no BOL_CODIGOSOLICITACAO, que marca o boleto como
//registrado na API), codigo de barras, linha digitavel e o Pix, se veio.
var
  NossoNumero, Barras, Linha, Pix: String;
begin
  NossoNumero:=SoDigitos(Texto(Dados,'documento.nossoNumero'));
  Barras:=SoDigitos(Texto(Dados,'codigoBarras.codigoBarras'));
  Linha:=SoDigitos(Texto(Dados,'codigoBarras.linhaDigitavel'));
  Pix:=PixDoBoleto(Dados);
  if NossoNumero='' then Exit;

  FDM.Query1.Close;
  FDM.Query1.SQL.Clear;
  FDM.Query1.SQL.Add('update BOLETOS set BOL_NOSSONUMERO=:nossonumero, BOL_CODIGOSOLICITACAO=:nossonumero where BOL_CODIGO=:codigo and BOL_STATUS=''A''');
  FDM.Query1.ParamByName('nossonumero').AsString:=NossoNumero;
  FDM.Query1.ParamByName('codigo').AsInteger:=Codigo;
  FDM.Query1.ExecSQL;

  if (Length(Barras)=44) and (Length(Linha)=47) then
  begin
    FDM.Query1.Close;
    FDM.Query1.SQL.Clear;
    FDM.Query1.SQL.Add('update BOLETOS set BOL_CODIGOBARRAS=:barras, BOL_LINHADIGITAVEL=:linha where BOL_CODIGO=:codigo and BOL_STATUS=''A''');
    FDM.Query1.ParamByName('barras').AsString:=Barras;
    FDM.Query1.ParamByName('linha').AsString:=FormatarLinhaDigitavel(Linha);
    FDM.Query1.ParamByName('codigo').AsInteger:=Codigo;
    FDM.Query1.ExecSQL;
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

function DescricaoSituacao(Situacao: Integer): String;
begin
  case Situacao of
    0: Result:='EM ABERTO';
    SituacaoBaixado: Result:='BAIXADO';
    SituacaoLiquidado: Result:='LIQUIDADO';
  else
    Result:='SITUACAO '+Situacao.ToString;
  end;
end;

procedure TAilosAPI.Registrar(Codigo: Integer; Resultados: TJSONArray);
//gera e registra o boleto na Ailos. Depois de registrado, a Ailos nao aceita instrucao nenhuma pela API.
var
  Corpo: TJSONObject;
  JSON: TJSONValue;
  Dados: TJSONObject;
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
    if (FDM.TBBoletosBOL_CODIGOSOLICITACAO.Value<>'') or (FDM.TBBoletosBOL_QRCODEPIX.Value<>'') then
    begin
      Resultados.AddElement(ResultadoBoleto(FDM,'','BOLETO JÁ REGISTRADO.',0));
      Exit;
    end;

    Corpo:=MontarBoleto;
    try
      try
        Resposta:=Requisitar('POST','/v2/boletos/gerar/boleto/convenios/'+FConvenio.ToString,Corpo.ToJSON,Status);
      except on ex:Exception do
        begin
          //a requisicao pode ter chegado na Ailos: o boleto pode existir. Nao gera de novo sem consultar.
          Resultados.AddElement(ResultadoBoleto(FDM,'','SEM RESPOSTA DA AILOS ('+UpperCase(ex.Message)+'). USE O DETALHAR ANTES DE REGISTRAR DE NOVO.',0));
          Exit;
        end;
      end;
    finally
      Corpo.Free;
    end;
    if Status=202 then
    begin
      Resultados.AddElement(ResultadoBoleto(FDM,'','A AILOS ESTÁ PROCESSANDO O BOLETO. USE O DETALHAR DAQUI A POUCO.',0));
      Exit;
    end;
    if (Status<>200) and (Status<>201) then
    begin
      Resultados.AddElement(ResultadoBoleto(FDM,'',MensagemErro(Status,Resposta),0));
      Exit;
    end;

    JSON:=TJSONObject.ParseJSONValue(Resposta);
    try
      Dados:=DadosBoleto(JSON);
      if Assigned(Dados) then AtualizarPeloRetorno(Codigo,Dados);
    finally
      JSON.Free;
    end;

    AbrirBoleto(Codigo,Resultados);
    if FDM.TBBoletosBOL_CODIGOSOLICITACAO.Value<>'' then
    Resultados.AddElement(ResultadoBoleto(FDM,'EM ABERTO','BOLETO REGISTRADO COM SUCESSO.',0)) else
    Resultados.AddElement(ResultadoBoleto(FDM,'','BOLETO ENVIADO, MAS A AILOS NÃO DEVOLVEU O NOSSO NÚMERO. USE O DETALHAR.',0));

  except on ex:Exception do
    Resultados.AddElement(ResultadoAPI(Codigo,0,'','','',UpperCase(ex.Message),0));
  end;
end;

procedure TAilosAPI.Detalhar(Codigo: Integer; Resultados: TJSONArray);
//consulta o boleto na Ailos e grava nosso numero, barras, linha digitavel e Pix (tambem serve para conferir um registro
//que ficou sem resposta).
var
  JSON: TJSONValue;
  Dados: TJSONObject;
  Situacao: Integer;
  Mensagem: String;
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
      AtualizarPeloRetorno(Codigo,Dados);
      Situacao:=StrToIntDef(Texto(Dados,'indicadorSituacaoBoleto'),-1);
    finally
      JSON.Free;
    end;

    AbrirBoleto(Codigo,Resultados);
    Mensagem:='BOLETO DETALHADO COM SUCESSO. SITUAÇÃO NA AILOS: '+DescricaoSituacao(Situacao)+'.';
    if (FDM.TBBoletosBOL_STATUS.Value='A') and (Situacao=SituacaoLiquidado) then
    Mensagem:=Mensagem+' USE O CONSULTAR PAGAMENTOS PARA BAIXAR.';
    Resultados.AddElement(ResultadoBoleto(FDM,DescricaoSituacao(Situacao),Mensagem,0));

  except on ex:Exception do
    Resultados.AddElement(ResultadoAPI(Codigo,0,'','','',UpperCase(ex.Message),0));
  end;
end;

procedure TAilosAPI.Liquidar(Codigo: Integer; Vendedor: Integer; const Apelido: String; Resultados: TJSONArray);
//consulta o boleto marcado: pago = valor pago maior que zero, data de pagamento ou situacao 5 (liquidado). Baixa no
//sistema com a data e o valor do pagamento.
var
  JSON: TJSONValue;
  Dados: TJSONObject;
  Situacao: Integer;
  Mensagem, NomeSituacao: String;
  DataPagamento, DataBaixa: TDate;
  ValorPago: Extended;
  Pago: Boolean;
begin
  try
    if not AbrirBoleto(Codigo,Resultados) then Exit;

    if FDM.TBBoletosBOL_CODIGOSOLICITACAO.Value='' then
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
      Situacao:=StrToIntDef(Texto(Dados,'indicadorSituacaoBoleto'),-1);
      ValorPago:=Numero(Dados,'valorBoleto.valorPago');
      DataPagamento:=DataAilos(Texto(Dados,'pagamento.dataPagamento'));
      DataBaixa:=DataAilos(Texto(Dados,'pagamento.dataBaixadoBoleto'));
    finally
      JSON.Free;
    end;
    NomeSituacao:=DescricaoSituacao(Situacao);
    Pago:=(ValorPago>0) or (DataPagamento>0) or (Situacao=SituacaoLiquidado);

    if (not Pago) and (Situacao=SituacaoBaixado) then
    begin
      Resultados.AddElement(ResultadoBoleto(FDM,NomeSituacao,'ESTE BOLETO FOI BAIXADO NA AILOS'+IfThen(DataBaixa>0,' NO DIA '+DateToStr(DataBaixa),'')+'.',
        FDM.TBBoletosBOL_VALORPAGO.AsExtended));
      Exit;
    end;
    if not Pago then
    begin
      Resultados.AddElement(ResultadoBoleto(FDM,NomeSituacao,'ESTE BOLETO AINDA NÃO FOI PAGO. ('+NomeSituacao+')',0));
      Exit;
    end;

    if FDM.TBBoletosBOL_STATUS.Value<>'A' then
    begin
      Resultados.AddElement(ResultadoBoleto(FDM,NomeSituacao,'BOLETO JÁ ESTÁ BAIXADO OU CANCELADO NO SISTEMA.',FDM.TBBoletosBOL_VALORPAGO.AsExtended));
      Exit;
    end;

    if DataPagamento=0 then DataPagamento:=Date;
    try
      //valor pago zero (nao veio na consulta) = valor total do boleto (BaixarBoleto).
      BaixarBoleto(FDM,Codigo,DataPagamento,ValorPago,Vendedor,Apelido);
      AbrirBoleto(Codigo,Resultados);
      Resultados.AddElement(ResultadoBoleto(FDM,'LIQUIDADO','BOLETO BAIXADO COM SUCESSO.',FDM.TBBoletosBOL_VALORPAGO.AsExtended));
    except on ex:Exception do
      Resultados.AddElement(ResultadoBoleto(FDM,'LIQUIDADO','BOLETO PAGO NA AILOS, MAS NÃO FOI BAIXADO: '+UpperCase(ex.Message),ValorPago));
    end;

  except on ex:Exception do
    Resultados.AddElement(ResultadoAPI(Codigo,0,'','','',UpperCase(ex.Message),0));
  end;
end;

initialization
  Lock:=TCriticalSection.Create;
  Sessoes:=TDictionary<String,TSessaoAilos>.Create;
  Pedidos:=TDictionary<String,TPedidoAilos>.Create;
  TokensApp:=TDictionary<String,TTokenApp>.Create;
  Renovador:=nil;

finalization
  if Assigned(Renovador) then
  begin
    Renovador.Terminate;
    Renovador.WaitFor;
    FreeAndNil(Renovador);
  end;
  FreeAndNil(Sessoes);
  FreeAndNil(Pedidos);
  FreeAndNil(TokensApp);
  FreeAndNil(Lock);

end.
