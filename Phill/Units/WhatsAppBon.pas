//Atualizacoes:
//2026.12.01 - Criada: cliente da Evolution API do Bon (bon.runtimesistemas.com.br), o servidor de WhatsApp das empresas do Angus.
//             Cada empresa e uma instancia da Evolution (angus_<hash da empresa>), conectada pelo QR Code com o numero dela.
//             HTTP pelo THTTPClient (WinHTTP do Windows): nao depende das DLLs do OpenSSL.
//2026.12.02 - Atendimento: ConfigurarWebhook (eventos das mensagens para o Phill, Bon.Webhook), WEBHOOKTOKEN no Parametros.ini,
//             NomeInstancia e os envios devolvem o id e o jid da mensagem (TBonEnvio) para o historico (WhatsAppConversas).
//2026.12.02 - Atendimento: EnviarMidia (imagem, video ou documento), BaixarMidia (chat/getBase64FromMediaMessage) e envio pelo jid
//             (contato @lid, sem telefone).
//2026.12.02 - ConsultarNumero (chat/whatsappNumbers): confere se o numero tem WhatsApp e devolve o jid (com ou sem o nono digito).
//2026.12.03 - Nome da instancia: angus_ + o CNPJ da empresa (EMP_CNPJ do angus.fdb, so os digitos), no lugar do hash.
//2026.12.03 - NomeInstancia sem cache: le o EMP_CNPJ a cada vez, para valer o CNPJ corrigido no Angus sem reiniciar o Phill.
//2026.12.03 - FotoPerfil (chat/fetchProfilePictureUrl): link da foto do perfil do contato, para o atendimento.
//2026.12.07 - Conectar(Recriar): com Recriar, a instancia que ja existe (e nao esta conectada) e apagada (instance/delete) e criada de
//             novo, para o numero novo nao herdar chats, contatos e o nome do perfil do numero anterior guardados na Evolution.
unit WhatsAppBon;

//##############################################################################
// Configuracao no Parametros.ini do Phill, secao [BON]:                      //
//   URL=https://bon.runtimesistemas.com.br  (padrao)                         //
//   APIKEY=<AUTHENTICATION_API_KEY do .env do Bon>                           //
//   WEBHOOKTOKEN=<texto aleatorio que a Evolution devolve no webhook>        //
// A chave e global (administra todas as instancias): fica so no Phill e no   //
// servidor do Bon, nunca vai para o Angus.                                   //
// Endpoints da Evolution API v2 usados: instance/create, instance/connect,   //
// instance/connectionState, instance/fetchInstances, instance/logout,        //
// instance/delete,                                                           //
// message/sendText, message/sendMedia, webhook/set e                         //
// chat/getBase64FromMediaMessage, chat/whatsappNumbers e                     //
// chat/fetchProfilePictureUrl.                                               //
//##############################################################################

interface

uses System.SysUtils, System.Classes, System.JSON;

type
  TBonEnvio = record
    Id: String;     //key.id da mensagem no WhatsApp
    Jid: String;    //remoteJid do destinatario
    Status: String; //status da Evolution (PENDING...)
  end;

  TBonAPI = class
  private
    FURL, FChave, FInstancia: String;
    function Requisitar(const Metodo, Caminho: String; Corpo: TJSONObject; out Status: Integer): TJSONValue;
    function MensagemErro(Status: Integer; Resposta: TJSONValue): String;
    function Destino(const Numero: String): String;
  public
    constructor Create(const Empresa: String);
    property Instancia: String read FInstancia;
    function Estado: String;
    procedure DadosConexao(out Numero, Nome: String);
    function Conectar(Recriar: Boolean = False): TJSONObject;
    procedure Desconectar;
    procedure ExcluirInstancia;
    procedure ExigirConectado;
    function EnviarTexto(const Numero, Texto: String): TBonEnvio;
    function EnviarDocumento(const Numero, Legenda, NomeArquivo, Base64: String): TBonEnvio;
    function EnviarMidia(const Numero, Tipo, MimeType, Legenda, NomeArquivo, Base64: String): TBonEnvio;
    function BaixarMidia(const IdWhats: String; var MimeType: String): String;
    function ConsultarNumero(const Numero: String): String;
    function FotoPerfil(const Jid: String): String;
    procedure ConfigurarWebhook(const URL, Token: String);
  end;

function NumeroWhatsApp(const Fone: String): String;
function BonConfigurado: Boolean;
function BonWebhookToken: String;
function NomeInstancia(const Empresa: String): String;
function InstanciaDoCNPJ(const CNPJ: String): String;

const
  EstadoConectado='open';
  EstadoDesconectado='close';
  EstadoConectando='connecting';
  EstadoInexistente='inexistente'; //a empresa ainda nao criou a instancia.

implementation
uses System.IniFiles, System.Net.HttpClient, System.Net.URLClient, DataModAngus;

procedure LerConfiguracao(out URL, Chave: String);
var Ini: TIniFile;
begin
  Ini:=TIniFile.Create(ExtractFilePath(ParamStr(0))+'Parametros.ini');
  try
    URL  :=Trim(Ini.ReadString('BON','URL','https://bon.runtimesistemas.com.br'));
    Chave:=Trim(Ini.ReadString('BON','APIKEY',''));
  finally
    Ini.Free;
  end;
  while URL.EndsWith('/') do Delete(URL,Length(URL),1);
end;

function BonConfigurado: Boolean;
var URL, Chave: String;
begin
  LerConfiguracao(URL,Chave);
  Result:=(URL<>'') and (Chave<>'');
end;

function BonWebhookToken: String;
//token que a Evolution manda no cabecalho x-bon-token do webhook (Bon.Webhook). Vazio = atendimento desligado.
var Ini: TIniFile;
begin
  Ini:=TIniFile.Create(ExtractFilePath(ParamStr(0))+'Parametros.ini');
  try
    Result:=Trim(Ini.ReadString('BON','WEBHOOKTOKEN',''));
  finally
    Ini.Free;
  end;
end;

function InstanciaDoCNPJ(const CNPJ: String): String;
//nome da instancia na Evolution: angus_ + os digitos do CNPJ (ou CPF) da empresa. Vazio se nao tiver digitos.
var i: Integer;
begin
  Result:='';
  for i:=1 to Length(CNPJ) do
    if CharInSet(CNPJ[i],['0'..'9']) then Result:=Result+CNPJ[i];
  if Result<>'' then Result:='angus_'+Result;
end;

function NomeInstancia(const Empresa: String): String;
//nome da instancia da empresa (EMP_HASH) pelo EMP_CNPJ do angus.fdb. Sem cache: o CNPJ corrigido no Angus vale na hora.
var DM: TDMAngus;
begin
  Result:='';
  if Trim(Empresa)='' then
  raise Exception.Create('Empresa não informada.');

  DM:=TDMAngus.Create(nil);
  try
    DM.Query1.Close;
    DM.Query1.SQL.Text:='select EMP_CNPJ from EMPRESAS where EMP_HASH=:hash';
    DM.Query1.ParamByName('hash').AsString:=Empresa;
    DM.Query1.Open;
    if DM.Query1.IsEmpty then
    raise Exception.Create('Empresa não encontrada.');
    Result:=InstanciaDoCNPJ(DM.Query1.FieldByName('EMP_CNPJ').AsString);
    DM.Query1.Close;
  finally
    DM.Free;
  end;
  if Result='' then
  raise Exception.Create('A empresa não tem CNPJ no cadastro do Angus: informe o CNPJ para usar o WhatsApp.');
end;

function EnvioDaResposta(Resposta: TJSONValue): TBonEnvio;
//{"key":{"remoteJid","fromMe","id"},"status":"PENDING",...} do sendText/sendMedia.
var V: TJSONValue;
begin
  Result.Id:='';
  Result.Jid:='';
  Result.Status:='';
  if not Assigned(Resposta) then Exit;
  V:=Resposta.FindValue('key.id');
  if Assigned(V) and not (V is TJSONNull) then Result.Id:=V.Value;
  V:=Resposta.FindValue('key.remoteJid');
  if Assigned(V) and not (V is TJSONNull) then Result.Jid:=V.Value;
  V:=Resposta.FindValue('status');
  if Assigned(V) and not (V is TJSONNull) then Result.Status:=V.Value;
end;

function NumeroWhatsApp(const Fone: String): String;
//numero no formato da Evolution: 55 + DDD + numero, so digitos. Aceita com ou sem 55, com ou sem o zero do DDD.
var i: Integer;
begin
  Result:='';
  for i:=1 to Length(Fone) do
    if CharInSet(Fone[i],['0'..'9']) then Result:=Result+Fone[i];
  while Result.StartsWith('0') do Delete(Result,1,1);
  if (Length(Result)=10) or (Length(Result)=11) then Result:='55'+Result;
  if (Length(Result)<12) or (Length(Result)>13) or not Result.StartsWith('55') then
  raise Exception.Create('Número de WhatsApp inválido: '+Fone+'. Informe o DDD e o número.');
end;

{ TBonAPI }

constructor TBonAPI.Create(const Empresa: String);
begin
  LerConfiguracao(FURL,FChave);
  if (FURL='') or (FChave='') then
  raise Exception.Create('O WhatsApp (Bon) não está configurado no Phill: informe a URL e a APIKEY na seção [BON] do Parametros.ini.');
  FInstancia:=NomeInstancia(Empresa);
end;

function TBonAPI.Requisitar(const Metodo, Caminho: String; Corpo: TJSONObject; out Status: Integer): TJSONValue;
//chama a Evolution e devolve o JSON da resposta (nil se nao for JSON). Quem chama libera o resultado.
var
  HTTP: THTTPClient;
  Resposta: IHTTPResponse;
  Fonte: TStringStream;
  URL: String;
begin
  Result:=nil;
  URL:=FURL+Caminho;
  HTTP:=THTTPClient.Create;
  try
    HTTP.ConnectionTimeout:=15000;
    HTTP.ResponseTimeout:=90000; //PDF grande pode demorar.
    HTTP.Accept:='application/json';
    HTTP.ContentType:='application/json';
    HTTP.CustomHeaders['apikey']:=FChave;
    try
      if Metodo='GET' then Resposta:=HTTP.Get(URL) else
      if Metodo='DELETE' then Resposta:=HTTP.Delete(URL) else
      begin
        if Assigned(Corpo) then
        Fonte:=TStringStream.Create(Corpo.ToJSON,TEncoding.UTF8) else
        Fonte:=TStringStream.Create('{}',TEncoding.UTF8);
        try
          Resposta:=HTTP.Post(URL,Fonte);
        finally
          Fonte.Free;
        end;
      end;
    except on ex:Exception do
      raise Exception.Create('Não foi possível falar com o servidor do WhatsApp (Bon): '+ex.Message);
    end;
    Status:=Resposta.StatusCode;
    Result:=TJSONObject.ParseJSONValue(Resposta.ContentAsString(TEncoding.UTF8));
  finally
    HTTP.Free;
  end;
end;

function TBonAPI.MensagemErro(Status: Integer; Resposta: TJSONValue): String;
//erros da Evolution: {"status":400,"error":"Bad Request","response":{"message":[...]}}.
var V: TJSONValue;
begin
  Result:='';
  if Assigned(Resposta) then
  begin
    V:=Resposta.FindValue('response.message');
    if V is TJSONArray then
    begin
      if TJSONArray(V).Count>0 then
      begin
        if TJSONArray(V).Items[0] is TJSONString then
        Result:=TJSONArray(V).Items[0].Value else
        Result:=TJSONArray(V).Items[0].ToJSON;
      end;
    end else
    if Assigned(V) then Result:=V.Value;
    if Result='' then
    begin
      V:=Resposta.FindValue('error');
      if Assigned(V) then Result:=V.Value;
    end;
    if Result='' then Result:=Copy(Resposta.ToJSON,1,300);
  end;
  Result:='Erro '+Status.ToString+' do servidor do WhatsApp (Bon). '+Trim(Result);
end;

function TBonAPI.Destino(const Numero: String): String;
//o numero (55 + DDD + numero) ou, no contato sem telefone (@lid), o jid inteiro.
begin
  if Pos('@',Numero)>0 then Result:=Numero else Result:=NumeroWhatsApp(Numero);
end;

function TBonAPI.Estado: String;
//open (conectado), close (desconectado), connecting (aguardando o QR Code) ou inexistente.
var
  Resposta, V: TJSONValue;
  Status: Integer;
begin
  Resposta:=Requisitar('GET','/instance/connectionState/'+FInstancia,nil,Status);
  try
    if Status=404 then Exit(EstadoInexistente);
    if Status<>200 then raise Exception.Create(MensagemErro(Status,Resposta));
    Result:='';
    if Assigned(Resposta) then
    begin
      V:=Resposta.FindValue('instance.state');
      if Assigned(V) then Result:=V.Value;
    end;
    if Result='' then Result:=EstadoDesconectado;
  finally
    Resposta.Free;
  end;
end;

procedure TBonAPI.DadosConexao(out Numero, Nome: String);
//numero (ownerJid) e nome do perfil do WhatsApp conectado.
var
  Resposta, Item, V: TJSONValue;
  Status: Integer;
begin
  Numero:='';
  Nome:='';
  Resposta:=Requisitar('GET','/instance/fetchInstances?instanceName='+FInstancia,nil,Status);
  try
    if (Status<>200) or not (Resposta is TJSONArray) or (TJSONArray(Resposta).Count=0) then Exit;
    Item:=TJSONArray(Resposta).Items[0];
    V:=Item.FindValue('ownerJid');
    if Assigned(V) and not (V is TJSONNull) then Numero:=V.Value.Split(['@'])[0];
    V:=Item.FindValue('profileName');
    if Assigned(V) and not (V is TJSONNull) then Nome:=V.Value;
  finally
    Resposta.Free;
  end;
end;

function TBonAPI.Conectar(Recriar: Boolean = False): TJSONObject;
//cria a instancia (se a empresa ainda nao tem) e devolve o QR Code para ler no celular: {ESTADO, QRCODE (data:image/png;base64,...), PAIRINGCODE}.
//Recriar (primeiro clique em Conectar no Angus): a instancia que ja existe e nao esta conectada e apagada e criada de novo, porque a
//Evolution guarda os chats, os contatos e o perfil do numero anterior e os reaproveitaria com o numero novo. As renovacoes do QR Code
//(a tela chama de novo a cada 30 s) vem sem Recriar, para nao derrubar um pareamento em andamento.
var
  Resposta, V: TJSONValue;
  Corpo: TJSONObject;
  Status, Tentativa: Integer;
  Atual, QRCode, Pareamento: String;
begin
  QRCode:='';
  Pareamento:='';
  Atual:=Estado;
  if Atual=EstadoConectado then
  begin
    Result:=TJSONObject.Create;
    Result.AddPair('ESTADO',Atual);
    Exit;
  end;

  if Recriar and (Atual<>EstadoInexistente) then
  begin
    ExcluirInstancia;
    Atual:=EstadoInexistente;
  end;

  if Atual=EstadoInexistente then
  begin
    //logo depois do delete a Evolution pode ainda nao ter liberado o nome: tenta de novo algumas vezes.
    Tentativa:=0;
    repeat
      Inc(Tentativa);
      Corpo:=TJSONObject.Create;
      try
        Corpo.AddPair('instanceName',FInstancia);
        Corpo.AddPair('qrcode',TJSONBool.Create(True));
        Corpo.AddPair('integration','WHATSAPP-BAILEYS');
        Resposta:=Requisitar('POST','/instance/create',Corpo,Status);
      finally
        Corpo.Free;
      end;
      if (Status=200) or (Status=201) or (Tentativa>=3) then Break;
      Resposta.Free;
      TThread.Sleep(1500);
    until False;
    try
      if (Status<>200) and (Status<>201) then raise Exception.Create(MensagemErro(Status,Resposta));
      if Assigned(Resposta) then
      begin
        V:=Resposta.FindValue('qrcode.base64');
        if Assigned(V) then QRCode:=V.Value;
        V:=Resposta.FindValue('qrcode.pairingCode');
        if Assigned(V) and not (V is TJSONNull) then Pareamento:=V.Value;
      end;
    finally
      Resposta.Free;
    end;
  end;

  if QRCode='' then
  begin
    Resposta:=Requisitar('GET','/instance/connect/'+FInstancia,nil,Status);
    try
      if Status<>200 then raise Exception.Create(MensagemErro(Status,Resposta));
      if Assigned(Resposta) then
      begin
        V:=Resposta.FindValue('base64');
        if Assigned(V) then QRCode:=V.Value;
        V:=Resposta.FindValue('pairingCode');
        if Assigned(V) and not (V is TJSONNull) then Pareamento:=V.Value;
      end;
    finally
      Resposta.Free;
    end;
  end;

  Result:=TJSONObject.Create;
  Result.AddPair('ESTADO',Estado);
  Result.AddPair('QRCODE',QRCode);
  Result.AddPair('PAIRINGCODE',Pareamento);
end;

procedure TBonAPI.ExcluirInstancia;
//apaga a instancia na Evolution (instance/delete), com os chats, contatos e mensagens que ela guardava.
var
  Resposta: TJSONValue;
  Status: Integer;
begin
  Resposta:=Requisitar('DELETE','/instance/delete/'+FInstancia,nil,Status);
  try
    if (Status<>200) and (Status<>201) and (Status<>404) then raise Exception.Create(MensagemErro(Status,Resposta));
  finally
    Resposta.Free;
  end;
end;

procedure TBonAPI.Desconectar;
//desconecta o numero (logout). A instancia continua: para conectar de novo, outro QR Code.
var
  Resposta: TJSONValue;
  Status: Integer;
begin
  if Estado=EstadoInexistente then Exit;
  Resposta:=Requisitar('DELETE','/instance/logout/'+FInstancia,nil,Status);
  try
    if (Status<>200) and (Status<>201) then raise Exception.Create(MensagemErro(Status,Resposta));
  finally
    Resposta.Free;
  end;
end;

procedure TBonAPI.ExigirConectado;
begin
  if Estado<>EstadoConectado then
  raise Exception.Create('O WhatsApp da empresa não está conectado. Conecte o número na tela WhatsApp (leitura do QR Code).');
end;

function TBonAPI.EnviarTexto(const Numero, Texto: String): TBonEnvio;
var
  Resposta: TJSONValue;
  Corpo: TJSONObject;
  Status: Integer;
begin
  if Trim(Texto)='' then raise Exception.Create('Informe a mensagem.');
  ExigirConectado;
  Corpo:=TJSONObject.Create;
  try
    Corpo.AddPair('number',Destino(Numero));
    Corpo.AddPair('text',Texto);
    Resposta:=Requisitar('POST','/message/sendText/'+FInstancia,Corpo,Status);
  finally
    Corpo.Free;
  end;
  try
    if (Status<>200) and (Status<>201) then raise Exception.Create(MensagemErro(Status,Resposta));
    Result:=EnvioDaResposta(Resposta);
  finally
    Resposta.Free;
  end;
end;

function TBonAPI.EnviarDocumento(const Numero, Legenda, NomeArquivo, Base64: String): TBonEnvio;
//PDF em base64 (sem o prefixo data:), com a mensagem como legenda.
var
  Resposta: TJSONValue;
  Corpo: TJSONObject;
  Status: Integer;
begin
  if Base64='' then raise Exception.Create('Documento vazio.');
  ExigirConectado;
  Corpo:=TJSONObject.Create;
  try
    Corpo.AddPair('number',Destino(Numero));
    Corpo.AddPair('mediatype','document');
    Corpo.AddPair('mimetype','application/pdf');
    Corpo.AddPair('caption',Legenda);
    //o TNetEncoding.Base64 (StreamToBase64) quebra a linha a cada 76 caracteres: a Evolution quer o base64 corrido.
    Corpo.AddPair('media',Base64.Replace(#13,'').Replace(#10,''));
    Corpo.AddPair('fileName',NomeArquivo);
    Resposta:=Requisitar('POST','/message/sendMedia/'+FInstancia,Corpo,Status);
  finally
    Corpo.Free;
  end;
  try
    if (Status<>200) and (Status<>201) then raise Exception.Create(MensagemErro(Status,Resposta));
    Result:=EnvioDaResposta(Resposta);
  finally
    Resposta.Free;
  end;
end;

function TBonAPI.EnviarMidia(const Numero, Tipo, MimeType, Legenda, NomeArquivo, Base64: String): TBonEnvio;
//Tipo: IMAGEM, VIDEO ou DOCUMENTO (o resto vai como documento). Base64 sem o prefixo data:.
var
  Resposta: TJSONValue;
  Corpo: TJSONObject;
  Status: Integer;
begin
  if Base64='' then raise Exception.Create('Arquivo vazio.');
  ExigirConectado;
  Corpo:=TJSONObject.Create;
  try
    Corpo.AddPair('number',Destino(Numero));
    if Tipo='IMAGEM' then Corpo.AddPair('mediatype','image') else
    if Tipo='VIDEO' then Corpo.AddPair('mediatype','video') else
    Corpo.AddPair('mediatype','document');
    Corpo.AddPair('mimetype',MimeType);
    Corpo.AddPair('caption',Legenda);
    Corpo.AddPair('media',Base64.Replace(#13,'').Replace(#10,''));
    Corpo.AddPair('fileName',NomeArquivo);
    Resposta:=Requisitar('POST','/message/sendMedia/'+FInstancia,Corpo,Status);
  finally
    Corpo.Free;
  end;
  try
    if (Status<>200) and (Status<>201) then raise Exception.Create(MensagemErro(Status,Resposta));
    Result:=EnvioDaResposta(Resposta);
  finally
    Resposta.Free;
  end;
end;

function TBonAPI.BaixarMidia(const IdWhats: String; var MimeType: String): String;
//arquivo da mensagem (imagem, audio, video, documento, figurinha) em base64, pela Evolution, que guarda as mensagens.
var
  Resposta, V: TJSONValue;
  Corpo, Mensagem, Chave: TJSONObject;
  Status: Integer;
begin
  Corpo:=TJSONObject.Create;
  try
    Mensagem:=TJSONObject.Create;
    Chave:=TJSONObject.Create;
    Chave.AddPair('id',IdWhats);
    Mensagem.AddPair('key',Chave);
    Corpo.AddPair('message',Mensagem);
    Corpo.AddPair('convertToMp4',TJSONBool.Create(False));
    Resposta:=Requisitar('POST','/chat/getBase64FromMediaMessage/'+FInstancia,Corpo,Status);
  finally
    Corpo.Free;
  end;
  try
    if (Status<>200) and (Status<>201) then raise Exception.Create(MensagemErro(Status,Resposta));
    Result:='';
    if Assigned(Resposta) then
    begin
      V:=Resposta.FindValue('base64');
      if Assigned(V) and not (V is TJSONNull) then Result:=V.Value;
      V:=Resposta.FindValue('mimetype');
      if Assigned(V) and not (V is TJSONNull) and (V.Value<>'') then MimeType:=V.Value;
    end;
    if Result='' then raise Exception.Create('O arquivo desta mensagem não está mais disponível no WhatsApp.');
  finally
    Resposta.Free;
  end;
end;

function TBonAPI.ConsultarNumero(const Numero: String): String;
//jid do numero no WhatsApp (ex.: 554199999999@s.whatsapp.net, as vezes sem o nono digito); vazio = o numero nao tem WhatsApp.
var
  Resposta, Item, V: TJSONValue;
  Corpo: TJSONObject;
  Numeros: TJSONArray;
  Status: Integer;
begin
  Result:='';
  ExigirConectado;
  Corpo:=TJSONObject.Create;
  try
    Numeros:=TJSONArray.Create;
    Numeros.Add(NumeroWhatsApp(Numero));
    Corpo.AddPair('numbers',Numeros);
    Resposta:=Requisitar('POST','/chat/whatsappNumbers/'+FInstancia,Corpo,Status);
  finally
    Corpo.Free;
  end;
  try
    if (Status<>200) and (Status<>201) then raise Exception.Create(MensagemErro(Status,Resposta));
    if (Resposta is TJSONArray) and (TJSONArray(Resposta).Count>0) then
    begin
      Item:=TJSONArray(Resposta).Items[0];
      V:=Item.FindValue('exists');
      if Assigned(V) and SameText(V.Value,'true') then
      begin
        V:=Item.FindValue('jid');
        if Assigned(V) and not (V is TJSONNull) then Result:=V.Value;
      end;
    end;
  finally
    Resposta.Free;
  end;
end;

function TBonAPI.FotoPerfil(const Jid: String): String;
//link da foto do perfil do contato (pps.whatsapp.net; expira em alguns dias, o parametro oe do link e a validade).
//Vazio = o contato nao tem foto ou nao mostra para este numero. Erro so quando a Evolution falha (instancia desconectada etc.).
var
  Resposta, V: TJSONValue;
  Corpo: TJSONObject;
  Status: Integer;
begin
  Result:='';
  Corpo:=TJSONObject.Create;
  try
    Corpo.AddPair('number',Destino(Jid));
    Resposta:=Requisitar('POST','/chat/fetchProfilePictureUrl/'+FInstancia,Corpo,Status);
  finally
    Corpo.Free;
  end;
  try
    if (Status<>200) and (Status<>201) then raise Exception.Create(MensagemErro(Status,Resposta));
    if Assigned(Resposta) then
    begin
      V:=Resposta.FindValue('profilePictureUrl');
      if Assigned(V) and not (V is TJSONNull) then Result:=Trim(V.Value);
    end;
  finally
    Resposta.Free;
  end;
end;

procedure TBonAPI.ConfigurarWebhook(const URL, Token: String);
//POST webhook/set: a Evolution manda para o Phill (Bon.Webhook) as mensagens recebidas, as enviadas (pelo celular e pela API) e os
//status (entregue/lida), com o token no cabecalho x-bon-token. Sem base64: a midia fica na Evolution.
var
  Resposta: TJSONValue;
  Corpo, Webhook, Cabecalhos: TJSONObject;
  Eventos: TJSONArray;
  Status: Integer;
begin
  Corpo:=TJSONObject.Create;
  try
    Webhook:=TJSONObject.Create;
    Corpo.AddPair('webhook',Webhook);
    Webhook.AddPair('enabled',TJSONBool.Create(True));
    Webhook.AddPair('url',URL);
    Cabecalhos:=TJSONObject.Create;
    Cabecalhos.AddPair('x-bon-token',Token);
    Webhook.AddPair('headers',Cabecalhos);
    Webhook.AddPair('byEvents',TJSONBool.Create(False));
    Webhook.AddPair('base64',TJSONBool.Create(False));
    Eventos:=TJSONArray.Create;
    Eventos.Add('MESSAGES_UPSERT');
    Eventos.Add('MESSAGES_UPDATE');
    Eventos.Add('SEND_MESSAGE');
    Eventos.Add('CONNECTION_UPDATE');
    Webhook.AddPair('events',Eventos);
    Resposta:=Requisitar('POST','/webhook/set/'+FInstancia,Corpo,Status);
  finally
    Corpo.Free;
  end;
  try
    if (Status<>200) and (Status<>201) then raise Exception.Create(MensagemErro(Status,Resposta));
  finally
    Resposta.Free;
  end;
end;

end.
