//Atualizacoes:
//2026.12.07 - Criada: confere o token do Cloudflare Turnstile (captcha do cadastro e do reset de senha do Angus) na API da Cloudflare.
unit Turnstile;

//##############################################################################
// O Angus manda o token no campo "captcha". O Phill confere em               //
// challenges.cloudflare.com/turnstile/v0/siteverify com a chave secreta do   //
// Parametros.ini, secao [TURNSTILE], CHAVESECRETA (a chave do site fica no   //
// .env do Angus, VITE_TURNSTILE). O token vale uma vez so e por 5 minutos.   //
// Sem a chave secreta configurada, a requisicao e recusada (falha fechada).  //
// HTTP pelo THTTPClient (WinHTTP), sem as DLLs do OpenSSL.                   //
//##############################################################################

interface

uses Horse;

procedure ConferirCaptcha(Req: THorseRequest; const Acao: String);

implementation
uses System.SysUtils, System.Classes, System.JSON, System.IniFiles, System.Net.HttpClient, System.Net.URLClient, Main;

const
  PrefixLog='TURNSTILE: ';
  URLVerificar='https://challenges.cloudflare.com/turnstile/v0/siteverify';

function ChaveSecreta: String;
var Ini: TIniFile;
begin
  Ini:=TIniFile.Create(ExtractFilePath(ParamStr(0))+'Parametros.ini');
  try
    Result:=Trim(Ini.ReadString('TURNSTILE','CHAVESECRETA',''));
  finally
    Ini.Free;
  end;
end;

procedure ConferirCaptcha(Req: THorseRequest; const Acao: String);
//gera excecao se o token (campo captcha) nao for valido. Acao: a mesma do PettCaptcha (acao="..."), conferida na resposta.
var
  Token, Chave, Erros: String;
  Http: THTTPClient;
  Campos: TStringList;
  Resposta: IHTTPResponse;
  Json: TJSONValue;
  Lista: TJSONArray;
  I: Integer;
begin
  Token:=Trim(Req.ContentFields.Field('captcha').AsString);
  if Token='' then
  raise Exception.Create('Faça a verificação de segurança (captcha).');
  Chave:=ChaveSecreta;
  if Chave='' then
  begin
    FormMain.Logar(PrefixLog+'chave secreta nao configurada (Parametros.ini, [TURNSTILE] CHAVESECRETA).');
    raise Exception.Create('A verificação de segurança (captcha) não está configurada no servidor.');
  end;

  Json:=nil;
  Http:=THTTPClient.Create;
  Campos:=TStringList.Create;
  try
    Http.ConnectionTimeout:=10000;
    Http.ResponseTimeout:=10000;
    Campos.Add('secret='+Chave);
    Campos.Add('response='+Token);
    Resposta:=Http.Post(URLVerificar,Campos);
    Json:=TJSONObject.ParseJSONValue(Resposta.ContentAsString(TEncoding.UTF8));
    if (Json=nil) or not Json.GetValue<Boolean>('success',False) then
    begin
      Erros:='';
      if (Json<>nil) and Json.TryGetValue<TJSONArray>('error-codes',Lista) then
        for I:=0 to Lista.Count-1 do Erros:=Erros+' '+Lista.Items[I].Value;
      FormMain.Logar(PrefixLog+'token recusado ('+Acao+'): HTTP '+Resposta.StatusCode.ToString+Erros);
      raise Exception.Create('A verificação de segurança expirou ou não é válida. Faça a verificação de novo.');
    end;
    if (Acao<>'') and (Json.GetValue<String>('action','')<>Acao) then
    begin
      FormMain.Logar(PrefixLog+'acao diferente: esperada '+Acao+', veio '+Json.GetValue<String>('action',''));
      raise Exception.Create('A verificação de segurança não é válida para esta tela. Faça a verificação de novo.');
    end;
  finally
    Json.Free;
    Campos.Free;
    Http.Free;
  end;
end;

end.
