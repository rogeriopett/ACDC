//Atualizacoes:
//2026.11.30 - Criada a partir do FormCst do Firenet (tabela CST da reforma tributaria): listar, visualizar, inserir, atualizar, excluir e localizar.
unit Firenet.Cst;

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

procedure GravarCampos(DM: TDMFirenet; Req: THorseRequest; Usuario: TJSONObject);
procedure AbrirCst(DM: TDMFirenet; const Codigo: String);
function Erro(const Msg: String): TJSONObject;

const
  PrefixLog='FIRENET.CST: ';
  Campos='CST_CODIGO, CST_DESCRICAO, CST_EXIGETRIBUTACAO, CST_REDALIQUOTA, CST_REDBASE, CST_DIFERIMENTO, CST_MONOFASICA, '+
         'CST_TRANSFCREDITO, CST_CREDPRESIBSZFM, CST_AJUSTECREDITO, CST_DTATUALIZACAO, CST_USUARIO';
  //campos S/N da tela (FormCst). O AfterInsert do Firenet grava 'N' em todos.
  CamposSN: array[0..7] of String = ('CST_EXIGETRIBUTACAO','CST_REDALIQUOTA','CST_REDBASE','CST_DIFERIMENTO',
    'CST_MONOFASICA','CST_TRANSFCREDITO','CST_CREDPRESIBSZFM','CST_AJUSTECREDITO');

implementation
uses Acessos, Funcoes;

procedure RegistrarRotas;
begin
  THorse.AddCallback(FormMain.Privado()).Post('/firenet/cst', VerificarOperacao);
  //controle de acessos (Acessos.pas). Livres: listar e localizar.
  RegistrarFuncao('firenet/cst','visualizar','CST (Reforma Tributária)','Visualizar');
  RegistrarFuncao('firenet/cst','atualizar', 'CST (Reforma Tributária)','Editar');
  RegistrarFuncao('firenet/cst','inserir',   'CST (Reforma Tributária)','Incluir');
  RegistrarFuncao('firenet/cst','excluir',   'CST (Reforma Tributária)','Excluir');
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
  Pagina, Registros, Skip: Integer;
  Where, CST_CODIGO, CST_DESCRICAO: String;
  Retorno: TJSONObject;
begin
  try
    Pagina       :=SoNumeros(Req.ContentFields.Field('pagina').AsString);
    CST_CODIGO   :=San(Req.ContentFields.Field('CST_CODIGO').AsString);
    CST_DESCRICAO:=San(Req.ContentFields.Field('CST_DESCRICAO').AsString);
    Where:='';
    if CST_CODIGO<>''    then Where:=Where+' and CST_CODIGO like '+QuotedStr(CST_CODIGO+'%');
    if CST_DESCRICAO<>'' then Where:=Where+' and CST_DESCRICAO containing '+QuotedStr(CST_DESCRICAO);

    FormMain.Logar(PrefixLog+'(listar) Pagina: '+Pagina.ToString+', CODIGO: '+CST_CODIGO+', DESCRICAO: '+CST_DESCRICAO);

    Registros:=StrToInt(FormMain.Edit2.Text);
    Skip:=Registros * (Pagina - 1);

    DM.Query1.Close;
    DM.Query1.SQL.Clear;
    DM.Query1.SQL.Add('select first('+Registros.ToString+') skip('+Skip.ToString+') '+Campos+' from CST where 1=1 '+Where+' order by CST_CODIGO');
    DM.Query1.Open;
    DM.Query1.FetchAll;

    Retorno:=TJSONObject.Create;
    Retorno.AddPair('erro','N');
    Retorno.AddPair('rpp',FormMain.Edit2.Text);
    Retorno.AddPair('contador',DM.Query1.RecordCount);
    Retorno.AddPair('msg',DM.Query1.ToJSONArray);

    Result:=Retorno;

  except on ex:exception do
    Result:=Erro(ex.Message);
  end;
end;

function Visualizar(DM: TDMFirenet; Req: THorseRequest): TJSONObject;
var
  Retorno: TJSONObject;
  CST_CODIGO: String;
begin
  try
    CST_CODIGO:=San(Req.ContentFields.Field('CST_CODIGO').AsString);

    FormMain.Logar(PrefixLog+'(visualizar) '+CST_CODIGO);

    AbrirCst(DM,CST_CODIGO);

    Retorno:=TJSONObject.Create;
    Retorno.AddPair('erro','N');
    Retorno.AddPair('msg',DM.TBCst.ToJSONObject);
    DM.TBCst.Close;

    Result:=Retorno;

  except on ex:Exception do
    Result:=Erro(ex.Message);
  end;
end;

function Atualizar(DM: TDMFirenet; Req: THorseRequest): TJSONObject;
var
  Retorno, Usuario: TJSONObject;
  CST_CODIGO: String;
begin
  Usuario:=nil;
  try
    CST_CODIGO:=San(Req.ContentFields.Field('CST_CODIGO').AsString);

    Usuario:=GetUserFromToken(Req);

    FormMain.Logar(PrefixLog+'(atualizar) '+CST_CODIGO);

    AbrirCst(DM,CST_CODIGO);

    DM.TBCst.Edit;
    GravarCampos(DM,Req,Usuario);
    DM.TBCst.Post;

    Retorno:=TJSONObject.Create;
    Retorno.AddPair('erro','N');
    Retorno.AddPair('msg',DM.TBCst.ToJSONObject);
    DM.TBCst.Close;

    Result:=Retorno;

  except on ex:Exception do
    Result:=Erro(ex.Message);
  end;
  FreeAndNil(Usuario); //o GetUserFromToken cria um objeto novo a cada chamada.
end;

function Inserir(DM: TDMFirenet; Req: THorseRequest): TJSONObject;
var
  Retorno, Usuario: TJSONObject;
  CST_CODIGO: String;
  i: Integer;
begin
  Usuario:=nil;
  try
    //o codigo e digitado; nao tem generator.
    CST_CODIGO:=San(Req.ContentFields.Field('CST_CODIGO').AsString);
    Obrigatorio(CST_CODIGO,'Código');

    Usuario:=GetUserFromToken(Req);

    FormMain.Logar(PrefixLog+'(inserir) '+CST_CODIGO);

    DM.TBCst.Close;
    DM.TBCst.ParamByName('codigo').AsString:=CST_CODIGO;
    DM.TBCst.Open;
    if not DM.TBCst.IsEmpty then
    raise Exception.Create('Já existe um CST com o código '+CST_CODIGO+'.');

    DM.TBCst.Insert;
    //igual ao AfterInsert da TBCst do Firenet.
    DM.TBCstCST_CODIGO.Value:=CST_CODIGO;
    for i:=Low(CamposSN) to High(CamposSN) do
    DM.TBCst.FieldByName(CamposSN[i]).AsString:='N';
    DM.TBCstCST_DTCADASTRO.Value:=Date;
    DM.TBCstCST_HRCADASTRO.Value:=Time;
    GravarCampos(DM,Req,Usuario);
    DM.TBCst.Post;

    Retorno:=TJSONObject.Create;
    Retorno.AddPair('erro','N');
    Retorno.AddPair('msg',DM.TBCst.ToJSONObject);
    DM.TBCst.Close;

    Result:=Retorno;

  except on ex:exception do
    Result:=Erro(ex.Message);
  end;
  FreeAndNil(Usuario); //o GetUserFromToken cria um objeto novo a cada chamada.
end;

function Excluir(DM: TDMFirenet; Req: THorseRequest): TJSONObject;
var
  CST_CODIGO: String;
  Retorno: TJSONObject;
begin
  try
    CST_CODIGO:=San(Req.ContentFields.Field('CST_CODIGO').AsString);
    if CST_CODIGO='' then
    raise Exception.Create('Código não informado');

    FormMain.Logar(PrefixLog+'(excluir) '+CST_CODIGO);

    AbrirCst(DM,CST_CODIGO);
    DM.TBCst.Delete;

    Retorno:=TJSONObject.Create;
    Retorno.AddPair('erro','N');
    Retorno.AddPair('msg','Registro eliminado com sucesso.');

    Result:=Retorno;

  except on ex:exception do
    Result:=Erro(ex.Message);
  end;
end;

function Localizar(DM: TDMFirenet; Req: THorseRequest): TJSONObject;
var
  CST_CODIGO: String;
  Retorno: TJSONObject;
begin
  try
    CST_CODIGO:=San(Req.ContentFields.Field('CST_CODIGO').AsString);
    if CST_CODIGO='' then
    raise Exception.Create('Código não informado');

    FormMain.Logar(PrefixLog+'(localizar) '+CST_CODIGO);

    DM.Query1.Close;
    DM.Query1.SQL.Clear;
    DM.Query1.SQL.Add('select '+Campos+' from CST where CST_CODIGO=:codigo');
    DM.Query1.ParamByName('codigo').AsString:=CST_CODIGO;
    DM.Query1.Open;
    if DM.Query1.IsEmpty then
    raise Exception.Create('CST não encontrado.');

    Retorno:=TJSONObject.Create;
    Retorno.AddPair('erro','N');
    Retorno.AddPair('msg',DM.Query1.ToJSONObject);
    Result:=Retorno;

  except on ex:exception do
    Result:=Erro(ex.Message);
  end;
end;

procedure GravarCampos(DM: TDMFirenet; Req: THorseRequest; Usuario: TJSONObject);
//campos da tela (FormCst) + o BeforePost da TBCst do Firenet (auditoria). O codigo nao muda na edicao.
var
  CST_DESCRICAO, Valor: String;
  i: Integer;
begin
  CST_DESCRICAO:=San(Req.ContentFields.Field('CST_DESCRICAO').AsString);
  Obrigatorio(CST_DESCRICAO,'Descrição');

  DM.TBCstCST_DESCRICAO.Value:=CST_DESCRICAO;
  //S/N: so grava S ou N (vazio mantem o valor atual).
  for i:=Low(CamposSN) to High(CamposSN) do
  begin
    Valor:=UpperCase(Trim(Req.ContentFields.Field(CamposSN[i]).AsString));
    if (Valor='S') or (Valor='N') then
    DM.TBCst.FieldByName(CamposSN[i]).AsString:=Valor;
  end;
  DM.TBCstCST_DTATUALIZACAO.Value:=Date;
  DM.TBCstCST_HRATUALIZACAO.Value:=Time;
  DM.TBCstCST_USUARIO.Value:=Usuario.GetValue<String>('USU_APELIDO');
end;

procedure AbrirCst(DM: TDMFirenet; const Codigo: String);
begin
  DM.TBCst.Close;
  DM.TBCst.ParamByName('codigo').AsString:=Codigo;
  DM.TBCst.Open;
  if DM.TBCst.IsEmpty then
  raise Exception.Create('Registro não encontrado.');
end;

function Erro(const Msg: String): TJSONObject;
begin
  Result:=TJSONObject.Create;
  Result.AddPair('erro','S');
  Result.AddPair('token','valido');
  Result.AddPair('msg',Msg);
end;

end.
