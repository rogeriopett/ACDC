//Atualizacoes:
//2026.12.02 - Criada a partir do FormAssuntos do Firenet: modelos de e-mail (assunto + texto em HTML ou texto puro), com o
//             relatorio do AssuntosFast. Padroes do AfterInsert e auditoria do BeforePost da TBAssuntos (DataMod2) ficam aqui.
unit Firenet.Assuntos;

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
function Relatorio(DM: TDMFirenet; Req: THorseRequest): TJSONObject;

const
  PrefixLog='FIRENET.ASSUNTOS: ';
  Campos='ASS_CODIGO, ASS_DESCRICAO, ASS_HTML, ASS_STATUS, ASS_DTATUALIZACAO, ASS_USUARIO';

implementation
uses Acessos, Funcoes, AssuntosFast;

function AssuntoJSON(DM: TDMFirenet; Codigo: Integer): TJSONObject; forward;
procedure LerCampos(Req: THorseRequest; out Descricao, HTML, Status, Texto: String); forward;
function RetornoOK(Msg: TJSONValue): TJSONObject; forward;
function RetornoErro(const Msg: String): TJSONObject; forward;

procedure RegistrarRotas;
begin
  THorse.AddCallback(FormMain.Privado()).Post('/firenet/assuntos', VerificarOperacao);
  //controle de acessos (Acessos.pas). Livres: listar e localizar (a tela de envio de e-mails usa o localizar).
  RegistrarFuncao('firenet/assuntos','visualizar','Assuntos de E-mail','Visualizar');
  RegistrarFuncao('firenet/assuntos','atualizar', 'Assuntos de E-mail','Editar');
  RegistrarFuncao('firenet/assuntos','inserir',   'Assuntos de E-mail','Incluir');
  RegistrarFuncao('firenet/assuntos','excluir',   'Assuntos de E-mail','Excluir');
  RegistrarFuncao('firenet/assuntos','relatorio', 'Assuntos de E-mail','Imprimir');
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
      if Operacao='relatorio'  then Res.Send( Relatorio(DM,Req)  ).Status(200) else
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
  Pagina, Registros, Skip, ASS_CODIGO: Integer;
  Where, ASS_DESCRICAO, ASS_STATUS: String;
  Retorno: TJSONObject;
begin
  try
    Pagina       :=SoNumeros(Req.ContentFields.Field('pagina').AsString);
    ASS_CODIGO   :=SoNumeros(Req.ContentFields.Field('ASS_CODIGO').AsString);
    ASS_DESCRICAO:=San(Req.ContentFields.Field('ASS_DESCRICAO').AsString);
    ASS_STATUS   :=San(Req.ContentFields.Field('ASS_STATUS').AsString,3);
    Where:='';
    if ASS_CODIGO<>0     then Where:=Where+' and ASS_CODIGO='+ASS_CODIGO.ToString;
    if ASS_DESCRICAO<>'' then Where:=Where+' and ASS_DESCRICAO like '+QuotedStr(ASS_DESCRICAO+'%');
    if ASS_STATUS<>''    then Where:=Where+' and ASS_STATUS='+QuotedStr(Copy(ASS_STATUS,1,1));

    FormMain.Logar(PrefixLog+'(listar) Pagina: '+Pagina.ToString+', CODIGO: '+ASS_CODIGO.ToString+', DESCRICAO: '+ASS_DESCRICAO);

    Registros:=StrToInt(FormMain.Edit2.Text);
    Skip:=Registros * (Pagina - 1);

    DM.Query1.Close;
    DM.Query1.SQL.Clear;
    DM.Query1.SQL.Add('select first('+Registros.ToString+') skip('+Skip.ToString+') '+Campos+' from ASSUNTOS where 1=1 '+Where+' order by ASS_DESCRICAO');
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
var ASS_CODIGO: Integer;
begin
  try
    ASS_CODIGO:=SoNumeros(Req.ContentFields.Field('ASS_CODIGO').AsString);
    FormMain.Logar(PrefixLog+'(visualizar) '+ASS_CODIGO.ToString);
    Result:=RetornoOK(AssuntoJSON(DM,ASS_CODIGO));

  except on ex:Exception do
    Result:=RetornoErro(ex.Message);
  end;
end;

function Atualizar(DM: TDMFirenet; Req: THorseRequest): TJSONObject;
var
  Usuario: TJSONObject;
  ASS_CODIGO: Integer;
  Descricao, HTML, Status, Texto: String;
begin
  Usuario:=nil;
  try
    ASS_CODIGO:=SoNumeros(Req.ContentFields.Field('ASS_CODIGO').AsString);
    Obrigatorio(ASS_CODIGO.ToString,'Código','0');
    LerCampos(Req,Descricao,HTML,Status,Texto);
    if Status='' then Status:='A';
    if HTML='' then HTML:='S';
    FormMain.Logar(PrefixLog+'(atualizar) '+ASS_CODIGO.ToString);

    Usuario:=GetUserFromToken(Req);

    DM.Query1.Close;
    DM.Query1.SQL.Clear;
    DM.Query1.SQL.Add('update ASSUNTOS set ASS_DESCRICAO=:descricao, ASS_HTML=:html, ASS_STATUS=:status, ASS_TEXTO=:texto, '+
      'ASS_DTATUALIZACAO=:data, ASS_HRATUALIZACAO=:hora, ASS_USUARIO=:usuario where ASS_CODIGO=:codigo');
    DM.Query1.ParamByName('descricao').AsString:=Descricao;
    DM.Query1.ParamByName('html').AsString:=HTML;
    DM.Query1.ParamByName('status').AsString:=Status;
    DM.Query1.ParamByName('texto').AsWideMemo:=Texto;
    DM.Query1.ParamByName('data').AsDate:=Date;
    DM.Query1.ParamByName('hora').AsTime:=Time;
    DM.Query1.ParamByName('usuario').AsString:=Usuario.GetValue<String>('USU_APELIDO');
    DM.Query1.ParamByName('codigo').AsInteger:=ASS_CODIGO;
    DM.Query1.ExecSQL;
    if DM.Query1.RowsAffected=0 then
    raise Exception.Create('Registro não encontrado.');

    Result:=RetornoOK(AssuntoJSON(DM,ASS_CODIGO));

  except on ex:Exception do
    Result:=RetornoErro(ex.Message);
  end;
  FreeAndNil(Usuario); //o GetUserFromToken cria um objeto novo a cada chamada.
end;

function Inserir(DM: TDMFirenet; Req: THorseRequest): TJSONObject;
var
  Usuario: TJSONObject;
  ASS_CODIGO: Integer;
  Descricao, HTML, Status, Texto: String;
begin
  Usuario:=nil;
  try
    LerCampos(Req,Descricao,HTML,Status,Texto);
    //AfterInsert da TBAssuntos do Firenet: status A e HTML S.
    if Status='' then Status:='A';
    if HTML='' then HTML:='S';
    FormMain.Logar(PrefixLog+'(inserir) '+Descricao);

    Usuario:=GetUserFromToken(Req);

    DM.Query1.Close;
    DM.Query1.SQL.Clear;
    DM.Query1.SQL.Add('select gen_id(GEN_ASSUNTOS,1) as CODIGO from RDB$DATABASE');
    DM.Query1.Open;
    ASS_CODIGO:=DM.Query1.FieldByName('CODIGO').AsInteger;
    DM.Query1.Close;

    DM.Query1.SQL.Clear;
    DM.Query1.SQL.Add('insert into ASSUNTOS (ASS_CODIGO, ASS_DESCRICAO, ASS_HTML, ASS_STATUS, ASS_TEXTO, ASS_DTCADASTRO, ASS_HRCADASTRO, '+
      'ASS_DTATUALIZACAO, ASS_HRATUALIZACAO, ASS_USUARIO) values (:codigo, :descricao, :html, :status, :texto, :data, :hora, :data, :hora, :usuario)');
    DM.Query1.ParamByName('codigo').AsInteger:=ASS_CODIGO;
    DM.Query1.ParamByName('descricao').AsString:=Descricao;
    DM.Query1.ParamByName('html').AsString:=HTML;
    DM.Query1.ParamByName('status').AsString:=Status;
    DM.Query1.ParamByName('texto').AsWideMemo:=Texto;
    DM.Query1.ParamByName('data').AsDate:=Date;
    DM.Query1.ParamByName('hora').AsTime:=Time;
    DM.Query1.ParamByName('usuario').AsString:=Usuario.GetValue<String>('USU_APELIDO');
    DM.Query1.ExecSQL;

    Result:=RetornoOK(AssuntoJSON(DM,ASS_CODIGO));

  except on ex:exception do
    Result:=RetornoErro(ex.Message);
  end;
  FreeAndNil(Usuario); //o GetUserFromToken cria um objeto novo a cada chamada.
end;

function Excluir(DM: TDMFirenet; Req: THorseRequest): TJSONObject;
var ASS_CODIGO: Integer;
begin
  try
    ASS_CODIGO:=SoNumeros(Req.ContentFields.Field('ASS_CODIGO').AsString);
    if ASS_CODIGO=0 then
    raise Exception.Create('Código não informado.');
    FormMain.Logar(PrefixLog+'(excluir) '+ASS_CODIGO.ToString);

    //EMA_ASSUNTO e FK: o assunto usado no historico nao pode sair.
    DM.Query1.Close;
    DM.Query1.SQL.Clear;
    DM.Query1.SQL.Add('select count(*) as QTDE from EMAILS where EMA_ASSUNTO=:codigo');
    DM.Query1.ParamByName('codigo').AsInteger:=ASS_CODIGO;
    DM.Query1.Open;
    if DM.Query1.FieldByName('QTDE').AsInteger>0 then
    raise Exception.Create('Este assunto tem e-mails no histórico e não pode ser excluído. Inative o assunto.');
    DM.Query1.Close;

    DM.Query1.SQL.Clear;
    DM.Query1.SQL.Add('delete from ASSUNTOS where ASS_CODIGO=:codigo');
    DM.Query1.ParamByName('codigo').AsInteger:=ASS_CODIGO;
    DM.Query1.ExecSQL;
    if DM.Query1.RowsAffected=0 then
    raise Exception.Create('Registro não encontrado.');

    Result:=RetornoOK(TJSONString.Create('Registro eliminado com sucesso.'));

  except on ex:exception do
    Result:=RetornoErro(ex.Message);
  end;
end;

function Localizar(DM: TDMFirenet; Req: THorseRequest): TJSONObject;
//usada pelo PettFieldLoc e pela tela de envio (o texto do assunto vira a mensagem, como o DBEdit6Exit do FormEmailsEnviar).
var ASS_CODIGO: Integer;
begin
  try
    ASS_CODIGO:=SoNumeros(Req.ContentFields.Field('ASS_CODIGO').AsString);
    if ASS_CODIGO=0 then
    raise Exception.Create('Código não informado.');
    FormMain.Logar(PrefixLog+'(localizar) '+ASS_CODIGO.ToString);

    DM.Query1.Close;
    DM.Query1.SQL.Clear;
    DM.Query1.SQL.Add('select ASS_CODIGO, ASS_DESCRICAO, ASS_HTML, ASS_STATUS, ASS_TEXTO from ASSUNTOS where ASS_CODIGO=:codigo');
    DM.Query1.ParamByName('codigo').AsInteger:=ASS_CODIGO;
    DM.Query1.Open;
    if DM.Query1.IsEmpty then
    raise Exception.Create('Registro não localizado.');
    Result:=RetornoOK(DM.Query1.ToJSONObject);
    DM.Query1.Close;

  except on ex:exception do
    Result:=RetornoErro(ex.Message);
  end;
end;

function Relatorio(DM: TDMFirenet; Req: THorseRequest): TJSONObject;
//Relatorios2Click do FormAssuntos (frxReport1 do AssuntosFast).
var
  Usuario: TJSONObject;
  FormAssuntosFast: TFormAssuntosFast;
begin
  Usuario:=nil;
  FormAssuntosFast:=nil;
  try
    FormMain.Logar(PrefixLog+'(relatorio)');
    Usuario:=GetUserFromToken(Req);

    DM.TBEmpresa.Close;
    DM.TBEmpresa.ParamByName('codigo').AsInteger:=1;
    DM.TBEmpresa.Open;

    FormAssuntosFast:=TFormAssuntosFast.Create(nil);
    //conexao da requisicao (a do .dfm aponta para o DM de projeto, que pode ser de outra empresa).
    FormAssuntosFast.TR01.Connection:=DM.FDConnection1;
    FormAssuntosFast.QY01.Connection:=DM.FDConnection1;
    FormAssuntosFast.QY01.Close;
    FormAssuntosFast.QY01.Open;
    FormAssuntosFast.frxReport1.Variables['TITULO'] :=QuotedStr('Assuntos');
    CarregarLogoSVGFast(DM,FormAssuntosFast.frxReport1);
    FormAssuntosFast.frxReport1.Variables['USUARIO']:=QuotedStr(Usuario.GetValue<String>('USU_APELIDO'));
    FormAssuntosFast.frxReport1.Variables['HEADER1']:=QuotedStr(DM.TBEmpresaEMP_NOME.Value);
    FormAssuntosFast.frxReport1.Variables['HEADER2']:=QuotedStr(DM.TBEmpresaEMP_FONE1.Value+' - '+DM.TBEmpresaEMP_EMAIL.Value);
    FormAssuntosFast.frxReport1.Variables['HEADER3']:=QuotedStr(DM.TBEmpresaEMP_CNPJ.Value);

    Result:=RetornoOK(TJSONString.Create(ExportarRelatorioBase64(FormAssuntosFast.frxReport1,FormAssuntosFast.frxPDFExport1)));

  except on ex:Exception do
    begin
      FormMain.Logar(PrefixLog+'(relatorio) exception: '+ex.Message);
      Result:=RetornoErro(ex.Message);
    end;
  end;
  FreeAndNil(FormAssuntosFast);
  FreeAndNil(Usuario); //o GetUserFromToken cria um objeto novo a cada chamada.
end;

//###### AUXILIARES #######

function AssuntoJSON(DM: TDMFirenet; Codigo: Integer): TJSONObject;
begin
  DM.Query1.Close;
  DM.Query1.SQL.Clear;
  DM.Query1.SQL.Add('select ASS_CODIGO, ASS_DESCRICAO, ASS_HTML, ASS_STATUS, ASS_TEXTO, ASS_DTCADASTRO, ASS_HRCADASTRO, '+
    'ASS_DTATUALIZACAO, ASS_HRATUALIZACAO, ASS_USUARIO from ASSUNTOS where ASS_CODIGO=:codigo');
  DM.Query1.ParamByName('codigo').AsInteger:=Codigo;
  DM.Query1.Open;
  if DM.Query1.IsEmpty then
  raise Exception.Create('Registro não encontrado.');
  Result:=DM.Query1.ToJSONObject;
  DM.Query1.Close;
end;

procedure LerCampos(Req: THorseRequest; out Descricao, HTML, Status, Texto: String);
//campos do FormAssuntos. O texto (HTML do editor ou texto puro) vai como veio: e o corpo do e-mail.
begin
  Descricao:=Trim(San(Req.ContentFields.Field('ASS_DESCRICAO').AsString,0));
  HTML     :=San(Req.ContentFields.Field('ASS_HTML').AsString,3);
  Status   :=San(Req.ContentFields.Field('ASS_STATUS').AsString,3);
  Texto    :=Req.ContentFields.Field('ASS_TEXTO').AsString;

  Obrigatorio(Descricao,'Descrição');
  if Length(Descricao)>50 then
  raise Exception.Create('A descrição pode ter até 50 caracteres.');
  if (HTML<>'') and (HTML<>'S') and (HTML<>'N') then
  raise Exception.Create('HTML inválido (S/N).');
  if (Status<>'') and (Status<>'A') and (Status<>'I') then
  raise Exception.Create('Status inválido (A=Ativo, I=Inativo).');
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
