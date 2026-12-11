//Atualizacoes:
//2026.12.02 - Criada: rota publica /bon/webhook, que recebe da Evolution (Bon) as mensagens das instancias das empresas e grava o
//             historico do atendimento (WhatsAppConversas). O Phill configura o webhook de cada instancia (ConferirWebhook).
//2026.12.02 - URL do webhook com o api/ (o Phill fica atras do proxy em /api, como nos links do api/arquivo).
//2026.12.03 - A empresa da instancia e achada pelo CNPJ (angus_ + EMP_CNPJ so com digitos, InstanciaDoCNPJ do WhatsAppBon).
unit Bon.Webhook;

//##############################################################################
// Configuracao no Parametros.ini do Phill, secao [BON]:                      //
//   WEBHOOKTOKEN=<texto aleatorio>: a Evolution manda no cabecalho           //
//   x-bon-token, e o Phill recusa (401) o que vier sem ele. Sem o token, o   //
//   webhook nao e configurado e o atendimento fica desligado.                //
// A URL e a URL_SITE (secao [SITE]) + api/bon/webhook: o Phill precisa estar //
// acessivel pela internet nesse endereco, como no callback da Ailos.         //
// Eventos: MESSAGES_UPSERT (recebidas e enviadas pelo celular), SEND_MESSAGE //
// (enviadas pela API), MESSAGES_UPDATE (entregue/lida) e CONNECTION_UPDATE   //
// (so o log). Sem base64: a midia fica na Evolution.                         //
//##############################################################################

interface

uses Horse, System.JSON, System.SysUtils, WhatsAppBon;

procedure RegistrarRotas;
procedure Receber(Req: THorseRequest; Res: THorseResponse; Next: TProc);

procedure ConferirWebhook(Bon: TBonAPI; Forcar: Boolean);
function URLWebhook: String;

const
  PrefixLog='BON.WEBHOOK: ';

implementation
uses System.StrUtils, System.SyncObjs, System.Generics.Collections, Main, DataModAngus, DataModFirenet, WhatsAppConversas;

var
  Trava: TCriticalSection;
  Empresas: TDictionary<String,String>;       //instancia -> EMP_HASH
  Configuradas: TDictionary<String,Boolean>;  //instancias com o webhook configurado nesta execucao do Phill
  AvisouSemConfiguracao: Boolean;

procedure Processar(DM: TDMFirenet; const Evento: String; Dados: TJSONValue); forward;
function EmpresaDaInstancia(const Instancia: String): String; forward;

procedure RegistrarRotas;
begin
  //rota publica (sem o token do Angus): confere o WEBHOOKTOKEN.
  THorse.Post('/bon/webhook', Receber);
  FormMain.Logar(PrefixLog+'Registrou rotas.');
end;

procedure Receber(Req: THorseRequest; Res: THorseResponse; Next: TProc);
//responde 200 mesmo quando a gravacao falha (fica no log): a Evolution nao precisa repetir o evento.
var
  JSON, Dados: TJSONValue;
  DM: TDMFirenet;
  Token, Evento, Instancia, Empresa: String;
  i: Integer;
begin
  Token:=BonWebhookToken;
  if (Token='') or ((Req.Headers['x-bon-token']<>Token) and (Req.Query.Field('token').AsString<>Token)) then
  begin
    FormMain.Logar(PrefixLog+'token inválido.');
    Res.Send('não autorizado').Status(401);
    Exit;
  end;

  DM:=nil;
  JSON:=TJSONObject.ParseJSONValue(Req.Body);
  try
    try
      if not (JSON is TJSONObject) then raise Exception.Create('corpo inválido.');
      Evento:=LowerCase(ValorJSON(JSON,'event')).Replace('_','.');
      Instancia:=ValorJSON(JSON,'instance');

      if Evento='connection.update' then
      FormMain.Logar(PrefixLog+Instancia+' conexão: '+ValorJSON(JSON,'data.state')) else
      if (Evento='messages.upsert') or (Evento='send.message') or (Evento='messages.update') then
      begin
        Empresa:=EmpresaDaInstancia(Instancia);
        if Empresa='' then raise Exception.Create('instância sem empresa: '+Instancia);
        DM:=TDMFirenet.Create(nil);
        DM.SetarBancoEmpresa(Empresa);
        Dados:=JSON.FindValue('data');
        if Dados is TJSONArray then
        begin
          for i:=0 to TJSONArray(Dados).Count-1 do
          Processar(DM,Evento,TJSONArray(Dados).Items[i]);
        end else
        Processar(DM,Evento,Dados);
      end;
    except on ex:Exception do
      FormMain.Logar(PrefixLog+'('+Evento+') '+Instancia+' exception: '+ex.Message);
    end;
  finally
    FreeAndNil(DM);
    JSON.Free;
  end;
  Res.Send('ok').Status(200);
end;

procedure Processar(DM: TDMFirenet; const Evento: String; Dados: TJSONValue);
//um item do evento; o erro de um item nao impede os outros.
var
  M: TZapMensagem;
  Id: String;
begin
  try
    if Evento='messages.update' then
    begin
      Id:=ValorJSON(Dados,'keyId');
      if Id='' then Id:=ValorJSON(Dados,'key.id');
      AtualizarStatusMensagem(DM,Id,StatusEvolution(ValorJSON(Dados,'status')));
    end else
    if MensagemDoWebhook(Dados,M) then
    GravarMensagem(DM,M);
  except on ex:Exception do
    FormMain.Logar(PrefixLog+'('+Evento+') exception: '+ex.Message);
  end;
end;

function EmpresaDaInstancia(const Instancia: String): String;
//EMP_HASH da empresa ativa da instancia (angus_ + os digitos do EMP_CNPJ; InstanciaDoCNPJ do WhatsAppBon).
//Duas empresas ativas com o mesmo CNPJ dividiriam a instancia: fica a primeira, com aviso no log.
var
  DM: TDMAngus;
  Outras: String;
begin
  Result:='';
  if Instancia='' then Exit;
  Trava.Enter;
  try
    if Empresas.TryGetValue(Instancia,Result) then Exit;
  finally
    Trava.Leave;
  end;

  Outras:='';
  DM:=TDMAngus.Create(nil);
  try
    DM.Query1.Close;
    DM.Query1.SQL.Text:='select EMP_HASH, EMP_CNPJ from EMPRESAS where EMP_STATUS=''A'' order by EMP_CODIGO';
    DM.Query1.Open;
    while not DM.Query1.Eof do
    begin
      if InstanciaDoCNPJ(DM.Query1.FieldByName('EMP_CNPJ').AsString)=Instancia then
      begin
        if Result='' then
        Result:=DM.Query1.FieldByName('EMP_HASH').AsString else
        Outras:=Outras+' '+DM.Query1.FieldByName('EMP_HASH').AsString;
      end;
      DM.Query1.Next;
    end;
    DM.Query1.Close;
  finally
    DM.Free;
  end;
  if Outras<>'' then
  FormMain.Logar(PrefixLog+Instancia+': mais de uma empresa ativa com o mesmo CNPJ; usando '+Result+' (as outras:'+Outras+').');

  if Result<>'' then
  begin
    Trava.Enter;
    try
      Empresas.AddOrSetValue(Instancia,Result);
    finally
      Trava.Leave;
    end;
  end;
end;

function URLWebhook: String;
begin
  Result:=Trim(URL_SITE);
  if Result='' then Exit;
  if not EndsText('/',Result) then Result:=Result+'/';
  Result:=Result+'api/bon/webhook'; //o proxy do site manda o /api para o Phill.
end;

procedure ConferirWebhook(Bon: TBonAPI; Forcar: Boolean);
//configura o webhook da instancia na Evolution: uma vez por instancia enquanto o Phill estiver aberto (Forcar = sempre, no conectar).
//O erro vai so para o log, para nao atrapalhar a conexao e os envios.
var
  Feito: Boolean;
  Token, URL: String;
begin
  Trava.Enter;
  try
    Feito:=Configuradas.ContainsKey(Bon.Instancia);
  finally
    Trava.Leave;
  end;
  if Feito and not Forcar then Exit;

  Token:=BonWebhookToken;
  URL:=URLWebhook;
  if (Token='') or (URL='') then
  begin
    if not AvisouSemConfiguracao then
    FormMain.Logar(PrefixLog+'sem o WEBHOOKTOKEN ([BON]) ou a URL_SITE ([SITE]) no Parametros.ini: o atendimento pelo WhatsApp fica desligado.');
    AvisouSemConfiguracao:=True;
    Exit;
  end;

  try
    Bon.ConfigurarWebhook(URL,Token);
    Trava.Enter;
    try
      Configuradas.AddOrSetValue(Bon.Instancia,True);
    finally
      Trava.Leave;
    end;
    FormMain.Logar(PrefixLog+Bon.Instancia+' webhook configurado em '+URL+'.');
  except on ex:Exception do
    FormMain.Logar(PrefixLog+Bon.Instancia+' webhook não configurado: '+ex.Message);
  end;
end;

initialization
  Trava:=TCriticalSection.Create;
  Empresas:=TDictionary<String,String>.Create;
  Configuradas:=TDictionary<String,Boolean>.Create;
  AvisouSemConfiguracao:=False;

finalization
  Configuradas.Free;
  Empresas.Free;
  Trava.Free;

end.
