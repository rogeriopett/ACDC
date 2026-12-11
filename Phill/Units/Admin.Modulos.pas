//Atualizacoes:
//2026.12.10 - Criado: modulos do Angus (MODULOS) e os modulos habilitados em cada empresa (EMPRESASMODULOS). So o admin (Runtime) altera.
unit Admin.Modulos;

//##############################################################################
// Modulos do Angus. O item do menu (MENU.MEN_MODULO) e a rota do Phill       //
// (Acessos.RegistrarModulo) ligados a um modulo so valem para as empresas    //
// com o modulo habilitado (EMM_ACESSO='S') e o modulo ativo (MOD_STATUS='A').//
// A tabela MODULOS da base do Firenet e so do sistema desktop.               //
//##############################################################################

interface

uses Horse, System.JSON, System.SysUtils, DataSet.Serialize, Main, DataModAngus;

procedure RegistrarRotas;
procedure VerificarOperacao(Req: THorseRequest; Res: THorseResponse; Next: TProc);

function Listar(DM: TDMAngus; Req: THorseRequest): TJSONObject;
function Visualizar(DM: TDMAngus; Req: THorseRequest): TJSONObject;
function Inserir(DM: TDMAngus; Req: THorseRequest): TJSONObject;
function Atualizar(DM: TDMAngus; Req: THorseRequest): TJSONObject;
function Excluir(DM: TDMAngus; Req: THorseRequest): TJSONObject;
function ModulosEmpresa(DM: TDMAngus; Req: THorseRequest): TJSONObject;
function Acesso(DM: TDMAngus; Req: THorseRequest): TJSONObject;

const
  PrefixLog='ADMIN.MODULOS: ';

implementation
uses Acessos, Funcoes, System.StrUtils;

procedure RegistrarRotas;
begin
  THorse.AddCallback(FormMain.Privado()).Post('/admin/modulos', VerificarOperacao);
  FormMain.Logar(PrefixLog+'Registrou rotas.');
end;

procedure VerificarOperacao(Req: THorseRequest; Res: THorseResponse; Next: TProc);
var
  DM: TDMAngus;
  Retorno: TJSONObject;
  Operacao: String;
begin
  DM:=nil;
  try
    try
      ExigirAdmin(Req);
      DM:=TDMAngus.Create(nil);

      Operacao:=San(Req.ContentFields.Field('op').AsString);

      if Operacao='listar'     then Res.Send( Listar(DM,Req)         ).Status(200) else
      if Operacao='visualizar' then Res.Send( Visualizar(DM,Req)     ).Status(200) else
      if Operacao='inserir'    then Res.Send( Inserir(DM,Req)        ).Status(200) else
      if Operacao='atualizar'  then Res.Send( Atualizar(DM,Req)      ).Status(200) else
      if Operacao='excluir'    then Res.Send( Excluir(DM,Req)        ).Status(200) else
      if Operacao='empresa'    then Res.Send( ModulosEmpresa(DM,Req) ).Status(200) else
      if Operacao='acesso'     then Res.Send( Acesso(DM,Req)         ).Status(200) else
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

function RetornoErro(const Op: String; ex: Exception): TJSONObject;
begin
  FormMain.Logar(PrefixLog+'('+Op+') exception: '+ex.Message);
  Result:=TJSONObject.Create;
  Result.AddPair('erro','S');
  Result.AddPair('token','valido');
  Result.AddPair('msg',ex.Message);
end;

function UsuarioToken(Req: THorseRequest): Integer;
//USU_CODIGO do usuario logado (MOD_USUARIO e EMM_USUARIO sao o codigo do usuario).
var Usuario: TJSONObject;
begin
  Result:=0;
  Usuario:=GetUserFromToken(Req);
  try
    if Assigned(Usuario) then
    Usuario.TryGetValue<Integer>('USU_CODIGO',Result);
  finally
    FreeAndNil(Usuario);
  end;
end;

function Listar(DM: TDMAngus; Req: THorseRequest): TJSONObject;
//STATUS = A ou I filtra (o combo do editor de menus usa A); vazio = todos.
var
  Retorno: TJSONObject;
  Status: String;
begin
  try
    Status:=San(Req.ContentFields.Field('STATUS').AsString);
    FormMain.Logar(PrefixLog+'(listar) '+Status);

    DM.Query1.Close;
    DM.Query1.SQL.Clear;
    DM.Query1.SQL.Add('select MOD_CODIGO, MOD_DESCRICAO, MOD_STATUS, MOD_DTATUALIZACAO, MOD_HRATUALIZACAO, USU_APELIDO,');
    DM.Query1.SQL.Add('(select count(*) from EMPRESASMODULOS where EMM_MODULO=MOD_CODIGO and EMM_ACESSO=''S'') as EMPRESAS,');
    DM.Query1.SQL.Add('(select count(*) from MENU where MEN_MODULO=MOD_CODIGO) as MENUS');
    DM.Query1.SQL.Add('from MODULOS');
    DM.Query1.SQL.Add('left join USUARIOS on MOD_USUARIO=USU_CODIGO');
    if (Status='A') or (Status='I') then
    begin
      DM.Query1.SQL.Add('where MOD_STATUS=:status');
      DM.Query1.ParamByName('status').AsString:=Status;
    end;
    DM.Query1.SQL.Add('order by MOD_CODIGO');
    DM.Query1.Open;

    Retorno:=TJSONObject.Create;
    Retorno.AddPair('erro','N');
    Retorno.AddPair('msg',DM.Query1.ToJSONArray);
    DM.Query1.Close;
    Result:=Retorno;
  except on ex:Exception do
    Result:=RetornoErro('listar',ex);
  end;
end;

function Visualizar(DM: TDMAngus; Req: THorseRequest): TJSONObject;
var
  Retorno: TJSONObject;
  MOD_CODIGO: Integer;
begin
  try
    MOD_CODIGO:=SoNumeros(Req.ContentFields.Field('MOD_CODIGO').AsString);
    Obrigatorio(MOD_CODIGO.ToString,'Módulo','0');

    DM.TBModulos.Close;
    DM.TBModulos.ParamByName('codigo').AsInteger:=MOD_CODIGO;
    DM.TBModulos.Open;
    if DM.TBModulos.IsEmpty then
    raise Exception.Create('Módulo não encontrado.');

    Retorno:=TJSONObject.Create;
    Retorno.AddPair('erro','N');
    Retorno.AddPair('msg',DM.TBModulos.ToJSONObject);
    DM.TBModulos.Close;
    Result:=Retorno;
  except on ex:Exception do
    Result:=RetornoErro('visualizar',ex);
  end;
end;

function Inserir(DM: TDMAngus; Req: THorseRequest): TJSONObject;
//o codigo e digitado (100 basico, 400 clinica...), porque as units de rota usam o codigo fixo no RegistrarModulo.
var
  Retorno: TJSONObject;
  MOD_CODIGO: Integer;
  MOD_DESCRICAO: String;
begin
  try
    MOD_CODIGO:=SoNumeros(Req.ContentFields.Field('MOD_CODIGO').AsString);
    MOD_DESCRICAO:=San(Req.ContentFields.Field('MOD_DESCRICAO').AsString);
    Obrigatorio(MOD_CODIGO.ToString,'Código','0');
    Obrigatorio(MOD_DESCRICAO,'Descrição');
    FormMain.Logar(PrefixLog+'(inserir) '+MOD_CODIGO.ToString+' - '+MOD_DESCRICAO);

    DM.TBModulos.Close;
    DM.TBModulos.ParamByName('codigo').AsInteger:=MOD_CODIGO;
    DM.TBModulos.Open;
    if not DM.TBModulos.IsEmpty then
    raise Exception.Create('Já existe um módulo com o código '+MOD_CODIGO.ToString+'.');

    DM.TBModulos.Insert;
    DM.TBModulosMOD_CODIGO.Value:=MOD_CODIGO;
    DM.TBModulosMOD_DESCRICAO.Value:=MOD_DESCRICAO;
    DM.TBModulosMOD_STATUS.Value:='A';
    DM.TBModulosMOD_DTCADASTRO.Value:=Date;
    DM.TBModulosMOD_HRCADASTRO.Value:=Time;
    DM.TBModulosMOD_DTATUALIZACAO.Value:=Date;
    DM.TBModulosMOD_HRATUALIZACAO.Value:=Time;
    DM.TBModulosMOD_USUARIO.Value:=UsuarioToken(Req);
    DM.TBModulos.Post;

    Retorno:=TJSONObject.Create;
    Retorno.AddPair('erro','N');
    Retorno.AddPair('msg',DM.TBModulos.ToJSONObject);
    DM.TBModulos.Close;
    Result:=Retorno;
  except on ex:Exception do
    Result:=RetornoErro('inserir',ex);
  end;
end;

function Atualizar(DM: TDMAngus; Req: THorseRequest): TJSONObject;
//o codigo nao muda na edicao.
var
  Retorno: TJSONObject;
  MOD_CODIGO: Integer;
  MOD_DESCRICAO: String;
begin
  try
    MOD_CODIGO:=SoNumeros(Req.ContentFields.Field('MOD_CODIGO').AsString);
    MOD_DESCRICAO:=San(Req.ContentFields.Field('MOD_DESCRICAO').AsString);
    Obrigatorio(MOD_CODIGO.ToString,'Módulo','0');
    Obrigatorio(MOD_DESCRICAO,'Descrição');
    FormMain.Logar(PrefixLog+'(atualizar) '+MOD_CODIGO.ToString+' - '+MOD_DESCRICAO);

    DM.TBModulos.Close;
    DM.TBModulos.ParamByName('codigo').AsInteger:=MOD_CODIGO;
    DM.TBModulos.Open;
    if DM.TBModulos.IsEmpty then
    raise Exception.Create('Módulo não encontrado.');

    DM.TBModulos.Edit;
    DM.TBModulosMOD_DESCRICAO.Value:=MOD_DESCRICAO;
    DM.TBModulosMOD_STATUS.Value:=IfThen(San(Req.ContentFields.Field('MOD_STATUS').AsString)='I','I','A');
    DM.TBModulosMOD_DTATUALIZACAO.Value:=Date;
    DM.TBModulosMOD_HRATUALIZACAO.Value:=Time;
    DM.TBModulosMOD_USUARIO.Value:=UsuarioToken(Req);
    DM.TBModulos.Post;

    Retorno:=TJSONObject.Create;
    Retorno.AddPair('erro','N');
    Retorno.AddPair('msg',DM.TBModulos.ToJSONObject);
    DM.TBModulos.Close;
    Result:=Retorno;
  except on ex:Exception do
    Result:=RetornoErro('atualizar',ex);
  end;
end;

function Excluir(DM: TDMAngus; Req: THorseRequest): TJSONObject;
//nao exclui modulo ligado a itens do menu ou a rotas do Phill. As empresas que tinham o modulo saem junto (FK com cascade).
var
  Retorno: TJSONObject;
  MOD_CODIGO, Menus: Integer;
  Rotas: String;
begin
  try
    MOD_CODIGO:=SoNumeros(Req.ContentFields.Field('MOD_CODIGO').AsString);
    Obrigatorio(MOD_CODIGO.ToString,'Módulo','0');
    FormMain.Logar(PrefixLog+'(excluir) '+MOD_CODIGO.ToString);

    DM.Query1.Close;
    DM.Query1.SQL.Text:='select count(*) as QTDE from MENU where MEN_MODULO=:modulo';
    DM.Query1.ParamByName('modulo').AsInteger:=MOD_CODIGO;
    DM.Query1.Open;
    Menus:=DM.Query1.FieldByName('QTDE').AsInteger;
    DM.Query1.Close;
    if Menus>0 then
    raise Exception.Create('O módulo está ligado a '+Menus.ToString+' item(ns) do menu. Tire o módulo desses itens antes de excluir.');

    Rotas:=RotasDoModulo(MOD_CODIGO);
    if Rotas<>'' then
    raise Exception.Create('O módulo é usado pelas rotas do Phill: '+Rotas+'.');

    DM.TBModulos.Close;
    DM.TBModulos.ParamByName('codigo').AsInteger:=MOD_CODIGO;
    DM.TBModulos.Open;
    if DM.TBModulos.IsEmpty then
    raise Exception.Create('Módulo não encontrado.');
    DM.TBModulos.Delete;
    DM.TBModulos.Close;

    Retorno:=TJSONObject.Create;
    Retorno.AddPair('erro','N');
    Retorno.AddPair('msg','Módulo excluído.');
    Result:=Retorno;
  except on ex:Exception do
    Result:=RetornoErro('excluir',ex);
  end;
end;

function ModulosEmpresa(DM: TDMAngus; Req: THorseRequest): TJSONObject;
//todos os modulos com o ACESSO da empresa (EMPRESA = EMP_CODIGO); sem registro = N.
var
  Retorno: TJSONObject;
  Empresa: Integer;
begin
  try
    Empresa:=SoNumeros(Req.ContentFields.Field('EMPRESA').AsString);
    Obrigatorio(Empresa.ToString,'Empresa','0');
    FormMain.Logar(PrefixLog+'(empresa) '+Empresa.ToString);

    DM.Query1.Close;
    DM.Query1.SQL.Clear;
    DM.Query1.SQL.Add('select MOD_CODIGO, MOD_DESCRICAO, MOD_STATUS, coalesce(EMM_ACESSO,''N'') as ACESSO,');
    DM.Query1.SQL.Add('EMM_DTATUALIZACAO, EMM_HRATUALIZACAO, USU_APELIDO');
    DM.Query1.SQL.Add('from MODULOS');
    DM.Query1.SQL.Add('left join EMPRESASMODULOS on EMM_MODULO=MOD_CODIGO and EMM_EMPRESA=:empresa');
    DM.Query1.SQL.Add('left join USUARIOS on EMM_USUARIO=USU_CODIGO');
    DM.Query1.SQL.Add('order by MOD_CODIGO');
    DM.Query1.ParamByName('empresa').AsInteger:=Empresa;
    DM.Query1.Open;

    Retorno:=TJSONObject.Create;
    Retorno.AddPair('erro','N');
    Retorno.AddPair('msg',DM.Query1.ToJSONArray);
    DM.Query1.Close;
    Result:=Retorno;
  except on ex:Exception do
    Result:=RetornoErro('empresa',ex);
  end;
end;

function Acesso(DM: TDMAngus; Req: THorseRequest): TJSONObject;
//habilita (ACESSO=S) ou desabilita (N) o MODULO na EMPRESA (EMP_CODIGO). Devolve a lista da op empresa.
var
  Empresa, Modulo: Integer;
  Valor: String;
begin
  try
    Empresa:=SoNumeros(Req.ContentFields.Field('EMPRESA').AsString);
    Modulo:=SoNumeros(Req.ContentFields.Field('MODULO').AsString);
    Valor:=IfThen(San(Req.ContentFields.Field('ACESSO').AsString)='S','S','N');
    Obrigatorio(Empresa.ToString,'Empresa','0');
    Obrigatorio(Modulo.ToString,'Módulo','0');
    FormMain.Logar(PrefixLog+'(acesso) empresa '+Empresa.ToString+', modulo '+Modulo.ToString+' = '+Valor);

    DM.TBEmpresasModulos.Close;
    DM.TBEmpresasModulos.ParamByName('codigo').AsInteger:=Empresa;
    DM.TBEmpresasModulos.Open;
    if DM.TBEmpresasModulos.Locate('EMM_MODULO',Modulo,[]) then
    DM.TBEmpresasModulos.Edit else
    begin
      DM.TBEmpresasModulos.Insert;
      DM.TBEmpresasModulosEMM_EMPRESA.Value:=Empresa;
      DM.TBEmpresasModulosEMM_MODULO.Value:=Modulo;
      DM.TBEmpresasModulosEMM_DTCADASTRO.Value:=Date;
      DM.TBEmpresasModulosEMM_HRCADASTRO.Value:=Time;
    end;
    DM.TBEmpresasModulosEMM_ACESSO.Value:=Valor;
    DM.TBEmpresasModulosEMM_DTATUALIZACAO.Value:=Date;
    DM.TBEmpresasModulosEMM_HRATUALIZACAO.Value:=Time;
    DM.TBEmpresasModulosEMM_USUARIO.Value:=UsuarioToken(Req);
    DM.TBEmpresasModulos.Post;
    DM.TBEmpresasModulos.Close;

    Result:=ModulosEmpresa(DM,Req); //req contem EMPRESA.
  except on ex:Exception do
    Result:=RetornoErro('acesso',ex);
  end;
end;

end.
