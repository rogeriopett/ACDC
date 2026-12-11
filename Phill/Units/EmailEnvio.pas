//Atualizacoes:
//2026.12.02 - Criada: envio de e-mail pelas contas da empresa (EMAILSCONTAS), com o ACBrMail, como o EnviarEmailACBr do
//             FormEmailsEnviar do Firenet. Usada pelo historico de e-mails (Firenet.Emails) e pelo teste da conta
//             (Firenet.EmailsContas); serve tambem para enviar boletos, notas e pedidos por e-mail depois.
unit EmailEnvio;

interface

uses System.SysUtils, System.Classes, DataModFirenet;

type
  TAnexoEmail = record
    Nome: String;
    Dados: TMemoryStream; //quem monta a lista libera.
  end;

procedure EnviarEmailConta(DM: TDMFirenet; Conta: Integer; const Destinatarios, CopiaOculta, Assunto, Mensagem: String;
  HTML, Confirmacao: Boolean; const Anexos: TArray<TAnexoEmail>);
function SepararEmails(const Lista: String): TArray<String>;
procedure ConferirEmails(const Lista, Rotulo: String; Obrigatorio: Boolean);

implementation
uses ACBrMail, blcksock;

function SepararEmails(const Lista: String): TArray<String>;
//enderecos separados por virgula ou ponto e virgula (o Firenet so aceitava virgula); vazios saem.
var Item: String;
begin
  Result:=[];
  for Item in Lista.Replace(';',',').Split([',']) do
    if Trim(Item)<>'' then Result:=Result+[Trim(Item)];
end;

procedure ConferirEmails(const Lista, Rotulo: String; Obrigatorio: Boolean);
var Item: String;
  Emails: TArray<String>;
begin
  Emails:=SepararEmails(Lista);
  if Obrigatorio and (Length(Emails)=0) then
  raise Exception.Create('Informe '+Rotulo+'.');
  for Item in Emails do
    if (Pos('@',Item)<2) or (Pos('.',Copy(Item,Pos('@',Item)+1,MaxInt))=0) or (Pos(' ',Item)>0) then
    raise Exception.Create('E-mail inválido em '+Rotulo+': '+Item);
end;

procedure EnviarEmailConta(DM: TDMFirenet; Conta: Integer; const Destinatarios, CopiaOculta, Assunto, Mensagem: String;
  HTML, Confirmacao: Boolean; const Anexos: TArray<TAnexoEmail>);
//EnviarEmailACBr do FormEmailsEnviar: remetente e servidor da conta; Mensagem ja com a assinatura. Gera excecao se nao enviar.
var
  Mail: TACBrMail;
  Item: String;
  Anexo: TAnexoEmail;
begin
  ConferirEmails(Destinatarios,'os destinatários',True);
  ConferirEmails(CopiaOculta,'a cópia oculta',False);

  DM.Query1.Close;
  DM.Query1.SQL.Clear;
  DM.Query1.SQL.Add('select EMC_EMAIL, EMC_NOME, EMC_REPLYTO, EMC_SMTP, EMC_SMTPPORTA, EMC_LOGIN, EMC_SENHA, EMC_SSL, EMC_TLS, '+
    'EMC_TIMEOUT, EMC_STATUS from EMAILSCONTAS where EMC_CODIGO=:codigo');
  DM.Query1.ParamByName('codigo').AsInteger:=Conta;
  DM.Query1.Open;
  if DM.Query1.IsEmpty then
  raise Exception.Create('Conta de e-mail '+Conta.ToString+' não encontrada.');
  if DM.Query1.FieldByName('EMC_STATUS').AsString='I' then
  raise Exception.Create('A conta de e-mail '+DM.Query1.FieldByName('EMC_NOME').AsString+' está inativa.');
  if Trim(DM.Query1.FieldByName('EMC_SMTP').AsString)='' then
  raise Exception.Create('A conta de e-mail '+DM.Query1.FieldByName('EMC_NOME').AsString+' não tem o servidor SMTP.');

  Mail:=TACBrMail.Create(nil);
  try
    Mail.From:=DM.Query1.FieldByName('EMC_EMAIL').AsString;
    Mail.FromName:=DM.Query1.FieldByName('EMC_NOME').AsString;
    if Trim(DM.Query1.FieldByName('EMC_REPLYTO').AsString)<>'' then
    Mail.AddReplyTo(Trim(DM.Query1.FieldByName('EMC_REPLYTO').AsString));
    Mail.Host:=DM.Query1.FieldByName('EMC_SMTP').AsString;
    Mail.Port:=DM.Query1.FieldByName('EMC_SMTPPORTA').AsString;
    Mail.Username:=DM.Query1.FieldByName('EMC_LOGIN').AsString;
    Mail.Password:=DM.Query1.FieldByName('EMC_SENHA').AsString;
    Mail.SSLType:=TSSLType(LT_all);
    Mail.SetSSL:=DM.Query1.FieldByName('EMC_SSL').AsString='S';
    Mail.SetTLS:=DM.Query1.FieldByName('EMC_TLS').AsString='S';
    if DM.Query1.FieldByName('EMC_TIMEOUT').AsInteger>0 then
    Mail.TimeOut:=DM.Query1.FieldByName('EMC_TIMEOUT').AsInteger;
    Mail.Attempts:=2;
    Mail.ReadingConfirmation:=Confirmacao;
    DM.Query1.Close;

    for Item in SepararEmails(Destinatarios) do Mail.AddAddress(Item,'');
    for Item in SepararEmails(CopiaOculta) do Mail.AddBCC(Item);

    Mail.Subject:=Assunto;
    Mail.IsHTML:=HTML;
    if HTML then
    Mail.AltBody.Text:='Esta mensagem foi gerada em HTML.' else
    Mail.AltBody.Text:=Mensagem;
    Mail.Body.Text:=Mensagem;

    for Anexo in Anexos do
      if Assigned(Anexo.Dados) and (Anexo.Dados.Size>0) then
      Mail.AddAttachment(Anexo.Dados,Anexo.Nome,adAttachment);

    Mail.Send;
  finally
    Mail.Free;
  end;
end;

end.
