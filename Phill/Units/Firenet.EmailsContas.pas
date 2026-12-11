//Atualizacoes:
//2026.11.29 - Controle de acessos: funcoes registradas no RegistrarRotas (RegistrarFuncao); listar e localizar ficam livres.
//2026.11.30 - Libera o objeto do GetUserFromToken no fim das funcoes que o usam (vazava memoria a cada chamada).
//2026.12.02 - Revisada com o FormEmailsContas do Firenet: a senha nao volta para o front (SENHA=S/N diz se a conta tem) e nao
//             passa pelo San; vazia no atualizar mantem a atual. Padroes do AfterInsert da TBEmailsContas (DataMod2), op testar
//             (Enviar Email de Teste, pelo EmailEnvio) e localizar com e-mail, assinatura e confirmacao (tela de envio).
unit Firenet.EmailsContas;

interface

uses Horse, System.JSON, System.SysUtils, DataSet.Serialize, Main, DataModFirenet;

procedure RegistrarRotas;
procedure VerificarOperacao(Req: THorseRequest; Res: THorseResponse; Next: TProc);

function Listar(DM: TDMFirenet; Req: THorseRequest): TJSONObject;
function Visualizar(DM: TDMFirenet; Req: THorseRequest): TJSONObject;
function Atualizar(DM: TDMFirenet; Req: THorseRequest): TJSONObject;
function Inserir(DM: TDMFirenet; Req: THorseRequest): TJSONObject;
function Excluir(DM: TDMFirenet; Req: THorseRequest): TJSONObject;
function Localizar(DM: TDMFirenet; Req: THorseRequest): TJSONObject;
function Testar(DM: TDMFirenet; Req: THorseRequest): TJSONObject;

const
  PrefixLog='FIRENET.EMAILSCONTAS: ';
  Campos='EMC_CODIGO, EMC_NOME, EMC_EMAIL, EMC_SMTP, EMC_DTATUALIZACAO, EMC_STATUS';

implementation
uses Data.DB, Acessos, Funcoes, EmailEnvio;

procedure GravarCampos(DM: TDMFirenet; Req: THorseRequest; const Apelido: String; Inclusao: Boolean); forward;
procedure AbrirConta(DM: TDMFirenet; Codigo: Integer); forward;
function ContaJSON(DM: TDMFirenet): TJSONObject; forward;
function RetornoOK(Msg: TJSONValue): TJSONObject; forward;
function RetornoErro(const Msg: String): TJSONObject; forward;

procedure RegistrarRotas;
begin
  THorse.AddCallback(FormMain.Privado()).Post('/firenet/emailscontas', VerificarOperacao);
  //controle de acessos (Acessos.pas). Livres: listar, localizar e as leituras usadas por outras telas.
  RegistrarFuncao('firenet/emailscontas','visualizar','Contas de E-mail','Visualizar');
  RegistrarFuncao('firenet/emailscontas','atualizar', 'Contas de E-mail','Editar');
  RegistrarFuncao('firenet/emailscontas','inserir',   'Contas de E-mail','Incluir');
  RegistrarFuncao('firenet/emailscontas','excluir',   'Contas de E-mail','Excluir');
  RegistrarFuncao('firenet/emailscontas','testar',    'Contas de E-mail','Enviar e-mail de teste');
  FormMain.Logar(PrefixLog+'Registrou rotas.');
end;

procedure VerificarOperacao(Req: THorseRequest; Res: THorseResponse; Next: TProc);
var
  DM: TDMFirenet;
  Retorno: TJSONObject;
  Operacao, Empresa: String;
begin
  try
    try
      DM:=TDMFirenet.Create(nil);

      Operacao:=San(Req.ContentFields.Field('op').AsString);
      Empresa:=San(Req.ContentFields.Field('empresa').AsString);
      if Empresa='' then
      begin
        FormMain.Logar(PrefixLog+'sem empresa.');
        raise Exception.Create('Empresa não informada.');
      end;

      DM.SetarBancoEmpresa(Empresa);

      if Operacao='listar'     then Res.Send( Listar(DM,Req)     ).Status(200) else
      if Operacao='visualizar' then Res.Send( Visualizar(DM,Req) ).Status(200) else
      if Operacao='atualizar'  then Res.Send( Atualizar(DM,Req)  ).Status(200) else
      if Operacao='inserir'    then Res.Send( Inserir(DM,Req)    ).Status(200) else
      if Operacao='excluir'    then Res.Send( Excluir(DM,Req)    ).Status(200) else
      if Operacao='localizar'  then Res.Send( Localizar(DM,Req)  ).Status(200) else
      if Operacao='testar'     then Res.Send( Testar(DM,Req)     ).Status(200) else
      begin
        FormMain.Logar(PrefixLog+'sem op.');
        raise Exception.Create('Recurso não encontrado.');
      end;

    except on ex:Exception do
      begin
        Retorno:=TJSONObject.Create;
        Retorno.AddPair('erro','S');
        Retorno.AddPair('token','valido');
        Retorno.AddPair('msg',ex.Message);
        Res.Send<TJSONObject>(Retorno).Status(404);
      end;
    end;
  finally
     FreeAndNil(DM);
  end;
end;

function Listar(DM: TDMFirenet; Req: THorseRequest): TJSONObject;
var
  Pagina, Registros, Skip, EMC_CODIGO: Integer;
  Where, EMC_NOME, EMC_EMAIL, EMC_STATUS: String;
  Retorno: TJSONObject;
begin
  try
    Pagina    :=SoNumeros(Req.ContentFields.Field('pagina').AsString);
    EMC_CODIGO:=SoNumeros(Req.ContentFields.Field('EMC_CODIGO').AsString);
    EMC_NOME  :=San(Req.ContentFields.Field('EMC_NOME').AsString);
    EMC_EMAIL :=San(Req.ContentFields.Field('EMC_EMAIL').AsString);
    EMC_STATUS:=San(Req.ContentFields.Field('EMC_STATUS').AsString,3);
    Where:='';
    if EMC_CODIGO<>0  then Where:=Where+' and EMC_CODIGO='+EMC_CODIGO.ToString;
    if EMC_NOME<>''   then Where:=Where+' and EMC_NOME like '+QuotedStr(EMC_NOME+'%');
    if EMC_EMAIL<>''  then Where:=Where+' and EMC_EMAIL like '+QuotedStr(EMC_EMAIL+'%');
    if EMC_STATUS<>'' then Where:=Where+' and EMC_STATUS='+QuotedStr(Copy(EMC_STATUS,1,1));

    FormMain.Logar(PrefixLog+'(listar) Pagina: '+Pagina.ToString+', CODIGO: '+EMC_CODIGO.ToString+', NOME: '+EMC_NOME);

    Registros:=StrToInt(FormMain.Edit2.Text);
    Skip:=Registros * (Pagina - 1);

    DM.Query1.Close;
    DM.Query1.SQL.Clear;
    DM.Query1.SQL.Add('select first('+Registros.ToString+') skip('+Skip.ToString+') '+Campos+' from EMAILSCONTAS where 1=1 '+Where+' order by EMC_NOME');
    DM.Query1.Open;
    DM.Query1.FetchAll;

    Retorno:=TJSONObject.Create;
    Retorno.AddPair('erro','N');
    Retorno.AddPair('rpp',FormMain.Edit2.Text);
    Retorno.AddPair('contador',DM.Query1.RecordCount);
    Retorno.AddPair('msg',DM.Query1.ToJSONArray);
    Result:=Retorno;

  except on ex:exception do
    Result:=RetornoErro(ex.Message);
  end;
end;

function Visualizar(DM: TDMFirenet; Req: THorseRequest): TJSONObject;
var EMC_CODIGO: Integer;
begin
  try
    EMC_CODIGO:=SoNumeros(Req.ContentFields.Field('EMC_CODIGO').AsString);
    FormMain.Logar(PrefixLog+'(visualizar) '+EMC_CODIGO.ToString);

    AbrirConta(DM,EMC_CODIGO);
    Result:=RetornoOK(ContaJSON(DM));
    DM.TBEmailsContas.Close;

  except on ex:Exception do
    Result:=RetornoErro(ex.Message);
  end;
end;

function Atualizar(DM: TDMFirenet; Req: THorseRequest): TJSONObject;
var
  Usuario: TJSONObject;
  EMC_CODIGO: Integer;
begin
  Usuario:=nil;
  try
    EMC_CODIGO:=SoNumeros(Req.ContentFields.Field('EMC_CODIGO').AsString);
    Obrigatorio(EMC_CODIGO.ToString,'Código','0');
    FormMain.Logar(PrefixLog+'(atualizar) '+EMC_CODIGO.ToString);

    Usuario:=GetUserFromToken(Req);

    AbrirConta(DM,EMC_CODIGO);
    DM.TBEmailsContas.Edit;
    GravarCampos(DM,Req,Usuario.GetValue<String>('USU_APELIDO'),False);
    DM.TBEmailsContas.Post;

    Result:=RetornoOK(ContaJSON(DM));
    DM.TBEmailsContas.Close;

  except on ex:Exception do
    begin
      if DM.TBEmailsContas.State in [dsInsert, dsEdit] then DM.TBEmailsContas.Cancel;
      Result:=RetornoErro(ex.Message);
    end;
  end;
  FreeAndNil(Usuario); //o GetUserFromToken cria um objeto novo a cada chamada.
end;

function Inserir(DM: TDMFirenet; Req: THorseRequest): TJSONObject;
var Usuario: TJSONObject;
begin
  Usuario:=nil;
  try
    Usuario:=GetUserFromToken(Req);
    FormMain.Logar(PrefixLog+'(inserir) '+San(Req.ContentFields.Field('EMC_EMAIL').AsString,0));

    DM.TBEmailsContas.Close;
    DM.TBEmailsContas.ParamByName('codigo').AsInteger:=-1;
    DM.TBEmailsContas.Open;
    DM.TBEmailsContas.Insert;
    //AfterInsert da TBEmailsContas do Firenet (DataMod2).
    DM.TBEmailsContasEMC_CONFIRMACAO.Value:='N';
    DM.TBEmailsContasEMC_DTCADASTRO.Value:=Date;
    DM.TBEmailsContasEMC_HRCADASTRO.Value:=Time;
    DM.TBEmailsContasEMC_SSL.Value:='S';
    DM.TBEmailsContasEMC_STATUS.Value:='A';
    DM.TBEmailsContasEMC_TIMEOUT.Value:=20000;
    DM.TBEmailsContasEMC_TLS.Value:='S';
    GravarCampos(DM,Req,Usuario.GetValue<String>('USU_APELIDO'),True);
    DM.TBEmailsContas.Post; //o codigo vem do generator (InsertSQL do UPEmailsContas).

    Result:=RetornoOK(ContaJSON(DM));
    DM.TBEmailsContas.Close;

  except on ex:exception do
    begin
      if DM.TBEmailsContas.State in [dsInsert, dsEdit] then DM.TBEmailsContas.Cancel;
      Result:=RetornoErro(ex.Message);
    end;
  end;
  FreeAndNil(Usuario); //o GetUserFromToken cria um objeto novo a cada chamada.
end;

function Excluir(DM: TDMFirenet; Req: THorseRequest): TJSONObject;
var EMC_CODIGO: Integer;
begin
  try
    EMC_CODIGO:=SoNumeros(Req.ContentFields.Field('EMC_CODIGO').AsString);
    if EMC_CODIGO=0 then
    raise Exception.Create('Código não informado.');
    FormMain.Logar(PrefixLog+'(excluir) '+EMC_CODIGO.ToString);

    //a conta fica no historico dos e-mails enviados (EMA_EMAILCONTA).
    DM.Query1.Close;
    DM.Query1.SQL.Clear;
    DM.Query1.SQL.Add('select count(*) as QTDE from EMAILS where EMA_EMAILCONTA=:codigo');
    DM.Query1.ParamByName('codigo').AsInteger:=EMC_CODIGO;
    DM.Query1.Open;
    if DM.Query1.FieldByName('QTDE').AsInteger>0 then
    raise Exception.Create('Esta conta tem e-mails no histórico e não pode ser excluída. Inative a conta.');
    DM.Query1.Close;

    AbrirConta(DM,EMC_CODIGO);
    DM.TBEmailsContas.Delete;
    Result:=RetornoOK(TJSONString.Create('Registro eliminado com sucesso.'));

  except on ex:exception do
    Result:=RetornoErro(ex.Message);
  end;
end;

function Localizar(DM: TDMFirenet; Req: THorseRequest): TJSONObject;
//usada pelo PettFieldLoc e pela tela de envio (assinatura e confirmacao da conta, como o DBEdit2Exit do FormEmailsEnviar).
var EMC_CODIGO: Integer;
begin
  try
    EMC_CODIGO:=SoNumeros(Req.ContentFields.Field('EMC_CODIGO').AsString);
    if EMC_CODIGO=0 then
    raise Exception.Create('Código não informado.');
    FormMain.Logar(PrefixLog+'(localizar) '+EMC_CODIGO.ToString);

    DM.Query1.Close;
    DM.Query1.SQL.Clear;
    DM.Query1.SQL.Add('select EMC_CODIGO, EMC_NOME, EMC_EMAIL, EMC_ASSINATURA, EMC_CONFIRMACAO, EMC_STATUS from EMAILSCONTAS where EMC_CODIGO=:codigo');
    DM.Query1.ParamByName('codigo').AsInteger:=EMC_CODIGO;
    DM.Query1.Open;
    if DM.Query1.IsEmpty then
    raise Exception.Create('Registro não localizado.');
    Result:=RetornoOK(DM.Query1.ToJSONObject);
    DM.Query1.Close;

  except on ex:exception do
    Result:=RetornoErro(ex.Message);
  end;
end;

function Testar(DM: TDMFirenet; Req: THorseRequest): TJSONObject;
//EnviarEmailDeTeste1Click do FormEmailsContas (FormEmailsEnviarTeste): mensagem fixa para o DESTINATARIO informado.
var
  EMC_CODIGO: Integer;
  Destinatario: String;
begin
  try
    EMC_CODIGO:=SoNumeros(Req.ContentFields.Field('EMC_CODIGO').AsString);
    Destinatario:=Trim(Req.ContentFields.Field('DESTINATARIO').AsString);
    if EMC_CODIGO=0 then
    raise Exception.Create('Nenhuma conta de email selecionada.');
    FormMain.Logar(PrefixLog+'(testar) conta '+EMC_CODIGO.ToString+' para '+Destinatario);

    EnviarEmailConta(DM,EMC_CODIGO,Destinatario,'','[Angus] Teste de envio de email pelo sistema',
      '<html><body>Olá,<br/><br/><p>Se você está lendo esse email é porque o envio de emails pelo sistema <b>Angus</b> funcionou corretamente.</p>'+
      '<br/><br/><a href="https://www.runtimesistemas.com.br">Runtime Sistemas.</a><br/><br/></body></html>',True,False,[]);
    Result:=RetornoOK(TJSONString.Create('E-mail de teste enviado para '+Destinatario+'.'));

  except on ex:exception do
    begin
      FormMain.Logar(PrefixLog+'(testar) exception: '+ex.Message);
      Result:=RetornoErro('Não foi possível enviar o e-mail de teste: '+ex.Message);
    end;
  end;
end;

//###### AUXILIARES #######

procedure AbrirConta(DM: TDMFirenet; Codigo: Integer);
begin
  DM.TBEmailsContas.Close;
  DM.TBEmailsContas.ParamByName('codigo').AsInteger:=Codigo;
  DM.TBEmailsContas.Open;
  if DM.TBEmailsContas.IsEmpty then
  raise Exception.Create('Registro não encontrado.');
end;

function ContaJSON(DM: TDMFirenet): TJSONObject;
//registro sem a senha: SENHA = S se a conta tem senha gravada.
var Senha: TJSONPair;
begin
  Result:=DM.TBEmailsContas.ToJSONObject;
  Senha:=Result.RemovePair('EMC_SENHA');
  Senha.Free;
  if DM.TBEmailsContasEMC_SENHA.Value<>'' then
  Result.AddPair('SENHA','S') else
  Result.AddPair('SENHA','N');
end;

procedure GravarCampos(DM: TDMFirenet; Req: THorseRequest; const Apelido: String; Inclusao: Boolean);
//campos do FormEmailsContas + BeforePost (auditoria), com a TBEmailsContas em Insert/Edit.

  function Campo(const Nome: String): String;
  begin
    Result:=Trim(Req.ContentFields.Field(Nome).AsString);
  end;

  procedure SimNao(Field: TField);
  begin
    if Campo(Field.FieldName)<>'' then
    begin
      if (Campo(Field.FieldName)<>'S') and (Campo(Field.FieldName)<>'N') then
      raise Exception.Create('Valor inválido no campo '+Field.FieldName+' (S/N).');
      Field.AsString:=Campo(Field.FieldName);
    end;
  end;

  procedure Texto(Field: TField; const Valor: String; const Rotulo: String);
  begin
    if Length(Valor)>Field.Size then
    raise Exception.Create('O campo '+Rotulo+' pode ter até '+Field.Size.ToString+' caracteres.');
    Field.AsString:=Valor;
  end;

var Senha: String;
begin
  Obrigatorio(Campo('EMC_NOME'),'Nome');
  Obrigatorio(Campo('EMC_EMAIL'),'Email');
  Obrigatorio(Campo('EMC_SMTP'),'SMTP');
  ConferirEmails(Campo('EMC_EMAIL'),'o e-mail da conta',True);
  ConferirEmails(Campo('EMC_REPLYTO'),'o responder para',False);

  Texto(DM.TBEmailsContasEMC_NOME,San(Campo('EMC_NOME'),0),'Nome');
  Texto(DM.TBEmailsContasEMC_EMAIL,Campo('EMC_EMAIL'),'Email');
  Texto(DM.TBEmailsContasEMC_REPLYTO,Campo('EMC_REPLYTO'),'Responder para');
  Texto(DM.TBEmailsContasEMC_SMTP,San(Campo('EMC_SMTP'),0),'SMTP');
  Texto(DM.TBEmailsContasEMC_POP,San(Campo('EMC_POP'),0),'POP3');
  Texto(DM.TBEmailsContasEMC_LOGIN,Campo('EMC_LOGIN'),'Login');
  DM.TBEmailsContasEMC_SMTPPORTA.Value:=SoNumeros(Campo('EMC_SMTPPORTA'));
  DM.TBEmailsContasEMC_POPPORTA.Value:=SoNumeros(Campo('EMC_POPPORTA'));
  if Campo('EMC_TIMEOUT')<>'' then
  DM.TBEmailsContasEMC_TIMEOUT.Value:=SoNumeros(Campo('EMC_TIMEOUT'));
  SimNao(DM.TBEmailsContasEMC_CONFIRMACAO);
  SimNao(DM.TBEmailsContasEMC_SSL);
  SimNao(DM.TBEmailsContasEMC_TLS);
  if Campo('EMC_STATUS')<>'' then
  begin
    if (Campo('EMC_STATUS')<>'A') and (Campo('EMC_STATUS')<>'I') then
    raise Exception.Create('Status inválido (A=Ativo, I=Inativo).');
    DM.TBEmailsContasEMC_STATUS.Value:=Campo('EMC_STATUS');
  end;
  //assinatura em HTML (vai no fim de cada e-mail).
  DM.TBEmailsContasEMC_ASSINATURA.AsString:=Req.ContentFields.Field('EMC_ASSINATURA').AsString;

  //senha: sem o San (pode ter qualquer caractere). Vazia no atualizar mantem a atual.
  Senha:=Req.ContentFields.Field('EMC_SENHA').AsString;
  if Senha<>'' then
  Texto(DM.TBEmailsContasEMC_SENHA,Senha,'Senha') else
  if Inclusao then
  raise Exception.Create('Informe o campo Senha.');

  DM.TBEmailsContasEMC_DTATUALIZACAO.Value:=Date;
  DM.TBEmailsContasEMC_HRATUALIZACAO.Value:=Time;
  DM.TBEmailsContasEMC_USUARIO.Value:=Apelido;
end;

function RetornoOK(Msg: TJSONValue): TJSONObject;
begin
  Result:=TJSONObject.Create;
  Result.AddPair('erro','N');
  Result.AddPair('msg',Msg);
end;

function RetornoErro(const Msg: String): TJSONObject;
begin
  Result:=TJSONObject.Create;
  Result.AddPair('erro','S');
  Result.AddPair('token','valido');
  Result.AddPair('msg',Msg);
end;

end.
