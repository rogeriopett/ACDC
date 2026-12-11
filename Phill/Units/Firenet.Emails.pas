//Atualizacoes:
//2026.12.02 - Criada a partir do FormEmails (historico) e do FormEmailsEnviar do Firenet: listagem dos e-mails, visualizar,
//             enviar (novo ou reenviar o mesmo registro), excluir e os dados do cliente para a tela de envio. O envio e pelo
//             EmailEnvio (ACBrMail), com a conta escolhida (EMAILSCONTAS). Os anexos vem na requisicao e nao ficam guardados:
//             o EMA_ANEXO/2/3 grava so o nome do arquivo (no Firenet era o caminho no computador de quem enviou).
//2026.12.02 - Cliente: com o usuario ligado a um vendedor (USE_VENDEDOR), o vendedor do e-mail fica o dele (AfterInsert do Firenet) e o do cliente nao vem.
unit Firenet.Emails;

interface

uses Horse, System.JSON, System.SysUtils, DataSet.Serialize, Main, DataModFirenet;

procedure RegistrarRotas;
procedure VerificarOperacao(Req: THorseRequest; Res: THorseResponse; Next: TProc);

function Listar(DM: TDMFirenet; Req: THorseRequest): TJSONObject;
function Visualizar(DM: TDMFirenet; Req: THorseRequest): TJSONObject;
function Enviar(DM: TDMFirenet; Req: THorseRequest): TJSONObject;
function Excluir(DM: TDMFirenet; Req: THorseRequest): TJSONObject;
function Cliente(DM: TDMFirenet; Req: THorseRequest): TJSONObject;

const
  PrefixLog='FIRENET.EMAILS: ';
  CamposLista='EMA_CODIGO, EMA_DTCADASTRO, EMA_DTULTENVIO, EMA_CLIENTE, CLI_NOME, EMA_DESTINATARIOS, EMA_ASSUNTO, ASS_DESCRICAO, '+
    'EMA_EMAILCONTA, EMC_NOME, EMA_VENDEDOR, VEN_NOME, EMA_ENVIADO, EMA_CONFIRMACAO, EMA_USUARIO';
  Joins='left join ASSUNTOS on EMA_ASSUNTO=ASS_CODIGO '+
        'left join CLIENTES on EMA_CLIENTE=CLI_CODIGO '+
        'left join EMAILSCONTAS on EMA_EMAILCONTA=EMC_CODIGO '+
        'left join VENDEDORES on EMA_VENDEDOR=VEN_CODIGO ';
  TamanhoMaximoAnexos=20*1024*1024; //soma dos anexos (a maioria dos servidores aceita ate 25 MB).

implementation
uses System.Classes, System.StrUtils, Acessos, Funcoes, FuncoesFirenet, EmailEnvio;

function EmailJSON(DM: TDMFirenet; Codigo: Integer): TJSONObject; forward;
procedure Existe(DM: TDMFirenet; const Tabela, Campo: String; Codigo: Integer; const Rotulo: String); forward;
function RetornoOK(Msg: TJSONValue): TJSONObject; forward;
function RetornoErro(const Msg: String): TJSONObject; forward;

procedure RegistrarRotas;
begin
  THorse.AddCallback(FormMain.Privado()).Post('/firenet/emails', VerificarOperacao);
  //controle de acessos (Acessos.pas). Livres: listar e cliente (dados do cliente para a tela de envio).
  RegistrarFuncao('firenet/emails','visualizar','E-mails','Visualizar');
  RegistrarFuncao('firenet/emails','enviar',    'E-mails','Enviar e-mail');
  RegistrarFuncao('firenet/emails','excluir',   'E-mails','Excluir');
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
      if Operacao='enviar'     then Res.Send( Enviar(DM,Req)     ).Status(200) else
      if Operacao='excluir'    then Res.Send( Excluir(DM,Req)    ).Status(200) else
      if Operacao='cliente'    then Res.Send( Cliente(DM,Req)    ).Status(200) else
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
//filtros do FormEmailsLoc; mais recentes primeiro, como o QYEmails do FormEmails.
var
  Pagina, Registros, Skip, EMA_CODIGO, EMA_CLIENTE, EMA_ASSUNTO, EMA_EMAILCONTA, EMA_VENDEDOR: Integer;
  Where, CLI_NOME, EMA_DESTINATARIOS, EMA_ENVIADO: String;
  Retorno: TJSONObject;
begin
  try
    Pagina           :=SoNumeros(Req.ContentFields.Field('pagina').AsString);
    EMA_CODIGO       :=SoNumeros(Req.ContentFields.Field('EMA_CODIGO').AsString);
    EMA_CLIENTE      :=SoNumeros(Req.ContentFields.Field('EMA_CLIENTE').AsString);
    EMA_ASSUNTO      :=SoNumeros(Req.ContentFields.Field('EMA_ASSUNTO').AsString);
    EMA_EMAILCONTA   :=SoNumeros(Req.ContentFields.Field('EMA_EMAILCONTA').AsString);
    EMA_VENDEDOR     :=SoNumeros(Req.ContentFields.Field('EMA_VENDEDOR').AsString);
    CLI_NOME         :=San(Req.ContentFields.Field('CLI_NOME').AsString);
    EMA_DESTINATARIOS:=San(Req.ContentFields.Field('EMA_DESTINATARIOS').AsString,0);
    EMA_ENVIADO      :=San(Req.ContentFields.Field('EMA_ENVIADO').AsString,3);

    Where:='';
    if EMA_CODIGO<>0         then Where:=Where+' and EMA_CODIGO='+EMA_CODIGO.ToString;
    if EMA_CLIENTE<>0        then Where:=Where+' and EMA_CLIENTE='+EMA_CLIENTE.ToString;
    if EMA_ASSUNTO<>0        then Where:=Where+' and EMA_ASSUNTO='+EMA_ASSUNTO.ToString;
    if EMA_EMAILCONTA<>0     then Where:=Where+' and EMA_EMAILCONTA='+EMA_EMAILCONTA.ToString;
    if EMA_VENDEDOR<>0       then Where:=Where+' and EMA_VENDEDOR='+EMA_VENDEDOR.ToString;
    if CLI_NOME<>''          then Where:=Where+' and CLI_NOME like '+QuotedStr(CLI_NOME+'%');
    if EMA_DESTINATARIOS<>'' then Where:=Where+' and EMA_DESTINATARIOS containing '+QuotedStr(EMA_DESTINATARIOS);
    if EMA_ENVIADO<>''       then Where:=Where+' and EMA_ENVIADO='+QuotedStr(Copy(EMA_ENVIADO,1,1));
    if Req.ContentFields.Field('datainicial').AsString<>'' then
    Where:=Where+' and EMA_DTULTENVIO>='+QuotedStr(FormatDateTime('yyyy-mm-dd',Req.ContentFields.Field('datainicial').AsDate));
    if Req.ContentFields.Field('datafinal').AsString<>'' then
    Where:=Where+' and EMA_DTULTENVIO<='+QuotedStr(FormatDateTime('yyyy-mm-dd',Req.ContentFields.Field('datafinal').AsDate));

    FormMain.Logar(PrefixLog+'(listar) Pagina: '+Pagina.ToString+', CLIENTE: '+EMA_CLIENTE.ToString+', NOME: '+CLI_NOME);

    Registros:=StrToInt(FormMain.Edit2.Text);
    Skip:=Registros * (Pagina - 1);

    DM.Query1.Close;
    DM.Query1.SQL.Clear;
    DM.Query1.SQL.Add('select first('+Registros.ToString+') skip('+Skip.ToString+') '+CamposLista+' from EMAILS '+Joins+
      'where 1=1 '+Where+' order by EMA_DTULTENVIO desc, EMA_CODIGO desc');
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
var EMA_CODIGO: Integer;
begin
  try
    EMA_CODIGO:=SoNumeros(Req.ContentFields.Field('EMA_CODIGO').AsString);
    FormMain.Logar(PrefixLog+'(visualizar) '+EMA_CODIGO.ToString);
    Result:=RetornoOK(EmailJSON(DM,EMA_CODIGO));

  except on ex:Exception do
    Result:=RetornoErro(ex.Message);
  end;
end;

function Enviar(DM: TDMFirenet; Req: THorseRequest): TJSONObject;
//Enviar1Click do FormEmailsEnviar (EnviarEmailACBr). EMA_CODIGO vazio = novo; com codigo = reenviar o mesmo registro.
//Grava antes (EMA_ENVIADO=N), envia e marca EMA_ENVIADO=S. Se o envio falhar, o e-mail fica no historico como nao enviado.
//Anexos: os arquivos da requisicao (ate 3, como o Firenet).
var
  Usuario: TJSONObject;
  EMA_CODIGO, EMA_EMAILCONTA, EMA_CLIENTE, EMA_ASSUNTO, EMA_VENDEDOR, i, Total: Integer;
  Destinatarios, CopiaOculta, Confirmacao, HTML, Mensagem, Assinatura, Assunto, Apelido: String;
  Anexos: TArray<TAnexoEmail>;
  Anexo: TAnexoEmail;
  Novo: Boolean;

  function Campo(const Nome: String): String;
  begin
    Result:=Req.ContentFields.Field(Nome).AsString;
  end;

  function NomeAnexo(n: Integer): String;
  begin
    if n<Length(Anexos) then Result:=Copy(Anexos[n].Nome,1,200) else Result:='';
  end;

begin
  Usuario:=nil;
  Anexos:=[];
  try
    try
      EMA_CODIGO    :=SoNumeros(Campo('EMA_CODIGO'));
      EMA_EMAILCONTA:=SoNumeros(Campo('EMA_EMAILCONTA'));
      EMA_CLIENTE   :=SoNumeros(Campo('EMA_CLIENTE'));
      EMA_ASSUNTO   :=SoNumeros(Campo('EMA_ASSUNTO'));
      EMA_VENDEDOR  :=SoNumeros(Campo('EMA_VENDEDOR'));
      Destinatarios :=Trim(Campo('EMA_DESTINATARIOS'));
      CopiaOculta   :=Trim(Campo('EMA_COPIAOCULTA'));
      Confirmacao   :=IfThen(Campo('EMA_CONFIRMACAO')='S','S','N');
      HTML          :=IfThen(Campo('EMA_HTML')='N','N','S');
      Mensagem      :=Campo('EMA_MENSAGEM');
      Assinatura    :=Campo('EMA_ASSINATURA');

      //campos obrigatorios da EMAILS (NOT NULL / FK).
      Existe(DM,'EMAILSCONTAS','EMC_CODIGO',EMA_EMAILCONTA,'a conta de e-mail (remetente)');
      Existe(DM,'CLIENTES','CLI_CODIGO',EMA_CLIENTE,'o cliente');
      Existe(DM,'VENDEDORES','VEN_CODIGO',EMA_VENDEDOR,'o vendedor');
      Existe(DM,'ASSUNTOS','ASS_CODIGO',EMA_ASSUNTO,'o assunto');
      ConferirEmails(Destinatarios,'os destinatários',True);
      ConferirEmails(CopiaOculta,'a cópia oculta',False);
      if Length(Destinatarios)>300 then
      raise Exception.Create('Os destinatários podem ter até 300 caracteres.');
      if Length(CopiaOculta)>100 then
      raise Exception.Create('A cópia oculta pode ter até 100 caracteres.');
      if Trim(Mensagem)='' then
      raise Exception.Create('Informe a mensagem.');

      //o assunto do e-mail e a descricao do assunto (ASS_DESCRICAO), como no Firenet.
      DM.Query1.Close;
      DM.Query1.SQL.Clear;
      DM.Query1.SQL.Add('select ASS_DESCRICAO from ASSUNTOS where ASS_CODIGO=:codigo');
      DM.Query1.ParamByName('codigo').AsInteger:=EMA_ASSUNTO;
      DM.Query1.Open;
      Assunto:=DM.Query1.FieldByName('ASS_DESCRICAO').AsString;
      DM.Query1.Close;

      //anexos (ate 3).
      Total:=0;
      for i:=0 to Req.RawWebRequest.Files.Count-1 do
      begin
        if Length(Anexos)=3 then
        raise Exception.Create('São permitidos até 3 anexos.');
        Anexo.Nome:=ExtractFileName(Req.RawWebRequest.Files[i].FileName);
        Anexo.Dados:=TMemoryStream.Create;
        Anexos:=Anexos+[Anexo];
        Anexo.Dados.CopyFrom(Req.RawWebRequest.Files[i].Stream,0);
        Inc(Total,Anexo.Dados.Size);
      end;
      if Total>TamanhoMaximoAnexos then
      raise Exception.Create('Os anexos passam de 20 MB.');

      Usuario:=GetUserFromToken(Req);
      Apelido:=Usuario.GetValue<String>('USU_APELIDO');
      Novo:=EMA_CODIGO=0;
      FormMain.Logar(PrefixLog+'(enviar) '+IfThen(Novo,'novo','reenviar '+EMA_CODIGO.ToString)+' para '+Destinatarios+' por '+Apelido);

      //grava (BeforePost da TBEmails: auditoria e data do ultimo envio).
      DM.Query1.Close;
      DM.Query1.SQL.Clear;
      if Novo then
      begin
        DM.Query1.SQL.Add('select gen_id(GEN_EMAILS,1) as CODIGO from RDB$DATABASE');
        DM.Query1.Open;
        EMA_CODIGO:=DM.Query1.FieldByName('CODIGO').AsInteger;
        DM.Query1.Close;
        DM.Query1.SQL.Clear;
        DM.Query1.SQL.Add('insert into EMAILS (EMA_CODIGO, EMA_EMAILCONTA, EMA_CLIENTE, EMA_ASSUNTO, EMA_VENDEDOR, EMA_DESTINATARIOS, '+
          'EMA_COPIAOCULTA, EMA_CONFIRMACAO, EMA_HTML, EMA_MENSAGEM, EMA_ASSINATURA, EMA_ANEXO, EMA_ANEXO2, EMA_ANEXO3, EMA_ENVIADO, '+
          'EMA_DTCADASTRO, EMA_HRCADASTRO, EMA_DTATUALIZACAO, EMA_HRATUALIZACAO, EMA_DTULTENVIO, EMA_USUARIO) values (:codigo, :conta, '+
          ':cliente, :assunto, :vendedor, :destinatarios, :copia, :confirmacao, :html, :mensagem, :assinatura, :anexo, :anexo2, :anexo3, '+
          '''N'', :data, :hora, :data, :hora, :data, :usuario)');
      end else
      begin
        Existe(DM,'EMAILS','EMA_CODIGO',EMA_CODIGO,'o e-mail');
        DM.Query1.SQL.Add('update EMAILS set EMA_EMAILCONTA=:conta, EMA_CLIENTE=:cliente, EMA_ASSUNTO=:assunto, EMA_VENDEDOR=:vendedor, '+
          'EMA_DESTINATARIOS=:destinatarios, EMA_COPIAOCULTA=:copia, EMA_CONFIRMACAO=:confirmacao, EMA_HTML=:html, EMA_MENSAGEM=:mensagem, '+
          'EMA_ASSINATURA=:assinatura, EMA_ANEXO=:anexo, EMA_ANEXO2=:anexo2, EMA_ANEXO3=:anexo3, EMA_ENVIADO=''N'', '+
          'EMA_DTATUALIZACAO=:data, EMA_HRATUALIZACAO=:hora, EMA_DTULTENVIO=:data, EMA_USUARIO=:usuario where EMA_CODIGO=:codigo');
      end;
      DM.Query1.ParamByName('codigo').AsInteger:=EMA_CODIGO;
      DM.Query1.ParamByName('conta').AsInteger:=EMA_EMAILCONTA;
      DM.Query1.ParamByName('cliente').AsInteger:=EMA_CLIENTE;
      DM.Query1.ParamByName('assunto').AsInteger:=EMA_ASSUNTO;
      DM.Query1.ParamByName('vendedor').AsInteger:=EMA_VENDEDOR;
      DM.Query1.ParamByName('destinatarios').AsString:=Destinatarios;
      DM.Query1.ParamByName('copia').AsString:=CopiaOculta;
      DM.Query1.ParamByName('confirmacao').AsString:=Confirmacao;
      DM.Query1.ParamByName('html').AsString:=HTML;
      DM.Query1.ParamByName('mensagem').AsWideMemo:=Mensagem;
      DM.Query1.ParamByName('assinatura').AsWideMemo:=Assinatura;
      DM.Query1.ParamByName('anexo').AsString:=NomeAnexo(0);
      DM.Query1.ParamByName('anexo2').AsString:=NomeAnexo(1);
      DM.Query1.ParamByName('anexo3').AsString:=NomeAnexo(2);
      DM.Query1.ParamByName('data').AsDate:=Date;
      DM.Query1.ParamByName('hora').AsTime:=Time;
      DM.Query1.ParamByName('usuario').AsString:=Apelido;
      DM.Query1.ExecSQL;

      //envia: mensagem + assinatura, como no Firenet.
      try
        EnviarEmailConta(DM,EMA_EMAILCONTA,Destinatarios,CopiaOculta,Assunto,Mensagem+Assinatura,HTML='S',Confirmacao='S',Anexos);
      except on ex:Exception do
        raise Exception.Create('O e-mail foi gravado no histórico (código '+EMA_CODIGO.ToString+'), mas não foi enviado: '+ex.Message);
      end;

      DM.Query1.Close;
      DM.Query1.SQL.Clear;
      DM.Query1.SQL.Add('update EMAILS set EMA_ENVIADO=''S'' where EMA_CODIGO=:codigo');
      DM.Query1.ParamByName('codigo').AsInteger:=EMA_CODIGO;
      DM.Query1.ExecSQL;

      Result:=RetornoOK(EmailJSON(DM,EMA_CODIGO));
      Result.AddPair('aviso','E-mail enviado para '+Destinatarios+'.');

    except on ex:Exception do
      begin
        FormMain.Logar(PrefixLog+'(enviar) exception: '+ex.Message);
        Result:=RetornoErro(ex.Message);
      end;
    end;
  finally
    for Anexo in Anexos do Anexo.Dados.Free;
    FreeAndNil(Usuario); //o GetUserFromToken cria um objeto novo a cada chamada.
  end;
end;

function Excluir(DM: TDMFirenet; Req: THorseRequest): TJSONObject;
var EMA_CODIGO: Integer;
begin
  try
    EMA_CODIGO:=SoNumeros(Req.ContentFields.Field('EMA_CODIGO').AsString);
    if EMA_CODIGO=0 then
    raise Exception.Create('Código não informado.');
    FormMain.Logar(PrefixLog+'(excluir) '+EMA_CODIGO.ToString);

    DM.Query1.Close;
    DM.Query1.SQL.Clear;
    DM.Query1.SQL.Add('delete from EMAILS where EMA_CODIGO=:codigo');
    DM.Query1.ParamByName('codigo').AsInteger:=EMA_CODIGO;
    DM.Query1.ExecSQL;
    if DM.Query1.RowsAffected=0 then
    raise Exception.Create('Registro não encontrado.');

    Result:=RetornoOK(TJSONString.Create('Registro eliminado com sucesso.'));

  except on ex:exception do
    Result:=RetornoErro(ex.Message);
  end;
end;

function Cliente(DM: TDMFirenet; Req: THorseRequest): TJSONObject;
//DBEdit5Exit do FormEmailsEnviar: destinatarios = CLI_EMAIL + CLI_EMAIL2. O vendedor do e-mail e o do usuario (AfterInsert do
//Firenet, a tela pega pela op usuario de firenet/vendedores); so quando o usuario nao e vendedor vem o do cliente (EMA_VENDEDOR).
var
  Codigo: Integer;
  Dados: TJSONObject;
  Emails: String;
begin
  try
    Codigo:=SoNumeros(Req.ContentFields.Field('CLIENTE').AsString);
    if Codigo=0 then
    raise Exception.Create('Cliente não informado.');

    DM.Query1.Close;
    DM.Query1.SQL.Clear;
    DM.Query1.SQL.Add('select CLI_CODIGO, CLI_NOME, CLI_EMAIL, CLI_EMAIL2, CLI_VENDEDOR, VEN_NOME from CLIENTES '+
      'left join VENDEDORES on CLI_VENDEDOR=VEN_CODIGO where CLI_CODIGO=:codigo');
    DM.Query1.ParamByName('codigo').AsInteger:=Codigo;
    DM.Query1.Open;
    if DM.Query1.IsEmpty then
    raise Exception.Create('Cliente não encontrado.');

    Emails:=Trim(DM.Query1.FieldByName('CLI_EMAIL').AsString);
    if Trim(DM.Query1.FieldByName('CLI_EMAIL2').AsString)<>'' then
    begin
      if Emails<>'' then Emails:=Emails+',';
      Emails:=Emails+Trim(DM.Query1.FieldByName('CLI_EMAIL2').AsString);
    end;

    Dados:=TJSONObject.Create;
    Dados.AddPair('EMA_CLIENTE',TJSONNumber.Create(Codigo));
    Dados.AddPair('CLI_NOME',DM.Query1.FieldByName('CLI_NOME').AsString);
    Dados.AddPair('EMA_DESTINATARIOS',Emails);
    if VendedorUsuario(DM,Req)=0 then
    begin
      Dados.AddPair('EMA_VENDEDOR',DM.Query1.FieldByName('CLI_VENDEDOR').AsString);
      Dados.AddPair('VEN_NOME',DM.Query1.FieldByName('VEN_NOME').AsString);
    end;
    DM.Query1.Close;
    Result:=RetornoOK(Dados);

  except on ex:exception do
    Result:=RetornoErro(ex.Message);
  end;
end;

//###### AUXILIARES #######

function EmailJSON(DM: TDMFirenet; Codigo: Integer): TJSONObject;
//o registro com os nomes (sem nada da conta alem do nome e do e-mail: a senha nao sai daqui).
begin
  DM.Query1.Close;
  DM.Query1.SQL.Clear;
  DM.Query1.SQL.Add('select EMA_CODIGO, EMA_EMAILCONTA, EMA_CLIENTE, EMA_ASSUNTO, EMA_VENDEDOR, EMA_DESTINATARIOS, EMA_COPIAOCULTA, '+
    'EMA_CONFIRMACAO, EMA_HTML, EMA_MENSAGEM, EMA_ASSINATURA, EMA_ANEXO, EMA_ANEXO2, EMA_ANEXO3, EMA_ENVIADO, EMA_DTCADASTRO, '+
    'EMA_HRCADASTRO, EMA_DTATUALIZACAO, EMA_HRATUALIZACAO, EMA_DTULTENVIO, EMA_USUARIO, ASS_DESCRICAO, CLI_NOME, EMC_NOME, '+
    'EMC_EMAIL, VEN_NOME from EMAILS '+Joins+'where EMA_CODIGO=:codigo');
  DM.Query1.ParamByName('codigo').AsInteger:=Codigo;
  DM.Query1.Open;
  if DM.Query1.IsEmpty then
  raise Exception.Create('Registro não encontrado.');
  Result:=DM.Query1.ToJSONObject;
  DM.Query1.Close;
end;

procedure Existe(DM: TDMFirenet; const Tabela, Campo: String; Codigo: Integer; const Rotulo: String);
begin
  if Codigo=0 then
  raise Exception.Create('Informe '+Rotulo+'.');
  DM.Query1.Close;
  DM.Query1.SQL.Clear;
  DM.Query1.SQL.Add('select count(*) as QTDE from '+Tabela+' where '+Campo+'=:codigo');
  DM.Query1.ParamByName('codigo').AsInteger:=Codigo;
  DM.Query1.Open;
  if DM.Query1.FieldByName('QTDE').AsInteger=0 then
  raise Exception.Create(UpperCase(Copy(Rotulo,1,1))+Copy(Rotulo,2,MaxInt)+' '+Codigo.ToString+' não foi encontrado(a).');
  DM.Query1.Close;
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
