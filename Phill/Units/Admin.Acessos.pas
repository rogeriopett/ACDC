//Atualizacoes:
//2026.11.29 - Criado: acessos do usuario x empresa (controle de acessos do Angus, tabelas FUNCOES/ACESSOS).
unit Admin.Acessos;

interface

uses Horse, System.JSON, System.SysUtils, DataSet.Serialize, Main, DataModAngus;

procedure RegistrarRotas;
procedure VerificarOperacao(Req: THorseRequest; Res: THorseResponse; Next: TProc);

function Listar(DM: TDMAngus; Req: THorseRequest): TJSONObject;
function Acesso(DM: TDMAngus; Req: THorseRequest): TJSONObject;
function Todos(DM: TDMAngus; Req: THorseRequest): TJSONObject;
function Copiar(DM: TDMAngus; Req: THorseRequest): TJSONObject;
function Perfil(DM: TDMAngus; Req: THorseRequest): TJSONObject;
function Usuarios(DM: TDMAngus; Req: THorseRequest): TJSONObject;

const
  PrefixLog='ADMIN.ACESSOS: ';

implementation
uses Acessos, Funcoes, System.StrUtils;

procedure RegistrarRotas;
begin
  THorse.AddCallback(FormMain.Privado()).Post('/admin/acessos', VerificarOperacao);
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

      if Operacao='listar'   then Res.Send( Listar(DM,Req)   ).Status(200) else
      if Operacao='acesso'   then Res.Send( Acesso(DM,Req)   ).Status(200) else
      if Operacao='todos'    then Res.Send( Todos(DM,Req)    ).Status(200) else
      if Operacao='copiar'   then Res.Send( Copiar(DM,Req)   ).Status(200) else
      if Operacao='perfil'   then Res.Send( Perfil(DM,Req)   ).Status(200) else
      if Operacao='usuarios' then Res.Send( Usuarios(DM,Req) ).Status(200) else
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

//le e valida usuario e empresa (todas as ops usam).
procedure LerUsuarioEmpresa(Req: THorseRequest; out Usuario, Empresa: Integer);
begin
  Usuario:=SoNumeros(Req.ContentFields.Field('USUARIO').AsString);
  Empresa:=SoNumeros(Req.ContentFields.Field('EMPRESA').AsString);
  Obrigatorio(Usuario.ToString,'Usuário','0');
  Obrigatorio(Empresa.ToString,'Empresa','0');
end;

function RetornoErro(const Op: String; ex: Exception): TJSONObject;
begin
  FormMain.Logar(PrefixLog+'('+Op+') exception: '+ex.Message);
  Result:=TJSONObject.Create;
  Result.AddPair('erro','S');
  Result.AddPair('token','valido');
  Result.AddPair('msg',ex.Message);
end;

function Listar(DM: TDMAngus; Req: THorseRequest): TJSONObject;
var
  Retorno: TJSONObject;
  Usuario, Empresa: Integer;
begin
  try
    LerUsuarioEmpresa(Req,Usuario,Empresa);
    FormMain.Logar(PrefixLog+'(listar) usuario '+Usuario.ToString+', empresa '+Empresa.ToString);

    DM.Query1.Close;
    DM.Query1.SQL.Text:=
      'select FUN_CODIGO, FUN_TELA, FUN_DESCRICAO, FUN_ROTA, FUN_OP, coalesce(ACE_ACESSO,''N'') as ACESSO from FUNCOES '+
      'left join ACESSOS on ACE_FUNCAO=FUN_CODIGO and ACE_USUARIO=:usuario and ACE_EMPRESA=:empresa '+
      'where FUN_STATUS=''A'' order by FUN_TELA, FUN_DESCRICAO';
    DM.Query1.ParamByName('usuario').AsInteger:=Usuario;
    DM.Query1.ParamByName('empresa').AsInteger:=Empresa;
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

function Acesso(DM: TDMAngus; Req: THorseRequest): TJSONObject;
var
  Retorno: TJSONObject;
  Usuario, Empresa, Funcao: Integer;
  Valor: String;
begin
  try
    LerUsuarioEmpresa(Req,Usuario,Empresa);
    Funcao:=SoNumeros(Req.ContentFields.Field('FUNCAO').AsString);
    Valor:=IfThen(San(Req.ContentFields.Field('ACESSO').AsString)='S','S','N');
    Obrigatorio(Funcao.ToString,'Função','0');
    FormMain.Logar(PrefixLog+'(acesso) usuario '+Usuario.ToString+', empresa '+Empresa.ToString+', funcao '+Funcao.ToString+' = '+Valor);

    DM.Query1.Close;
    DM.Query1.SQL.Text:=
      'update or insert into ACESSOS (ACE_USUARIO, ACE_EMPRESA, ACE_FUNCAO, ACE_ACESSO) '+
      'values (:usuario, :empresa, :funcao, :acesso) matching (ACE_USUARIO, ACE_EMPRESA, ACE_FUNCAO)';
    DM.Query1.ParamByName('usuario').AsInteger:=Usuario;
    DM.Query1.ParamByName('empresa').AsInteger:=Empresa;
    DM.Query1.ParamByName('funcao').AsInteger:=Funcao;
    DM.Query1.ParamByName('acesso').AsString:=Valor;
    DM.Query1.ExecSQL;

    Retorno:=TJSONObject.Create;
    Retorno.AddPair('erro','N');
    Retorno.AddPair('msg','Acesso alterado.');
    Result:=Retorno;
  except on ex:Exception do
    Result:=RetornoErro('acesso',ex);
  end;
end;

function Todos(DM: TDMAngus; Req: THorseRequest): TJSONObject;
var
  Retorno: TJSONObject;
  Usuario, Empresa: Integer;
  Valor: String;
begin
  try
    LerUsuarioEmpresa(Req,Usuario,Empresa);
    Valor:=IfThen(San(Req.ContentFields.Field('ACESSO').AsString)='S','S','N');
    FormMain.Logar(PrefixLog+'(todos) usuario '+Usuario.ToString+', empresa '+Empresa.ToString+' = '+Valor);

    DM.TRQuery1.StartTransaction;
    try
      DM.Query1.Close;
      DM.Query1.SQL.Text:='delete from ACESSOS where ACE_USUARIO=:usuario and ACE_EMPRESA=:empresa';
      DM.Query1.ParamByName('usuario').AsInteger:=Usuario;
      DM.Query1.ParamByName('empresa').AsInteger:=Empresa;
      DM.Query1.ExecSQL;

      DM.Query1.SQL.Text:=
        'insert into ACESSOS (ACE_USUARIO, ACE_EMPRESA, ACE_FUNCAO, ACE_ACESSO) '+
        'select cast(:usuario as integer), cast(:empresa as integer), FUN_CODIGO, cast(:acesso as varchar(1)) from FUNCOES';
      DM.Query1.ParamByName('usuario').AsInteger:=Usuario;
      DM.Query1.ParamByName('empresa').AsInteger:=Empresa;
      DM.Query1.ParamByName('acesso').AsString:=Valor;
      DM.Query1.ExecSQL;

      DM.TRQuery1.Commit;
    except
      DM.TRQuery1.Rollback;
      raise;
    end;

    Retorno:=TJSONObject.Create;
    Retorno.AddPair('erro','N');
    Retorno.AddPair('msg',IfThen(Valor='S','Todos os acessos foram liberados.','Todos os acessos foram bloqueados.'));
    Result:=Retorno;
  except on ex:Exception do
    Result:=RetornoErro('todos',ex);
  end;
end;

function Copiar(DM: TDMAngus; Req: THorseRequest): TJSONObject;
var
  Retorno: TJSONObject;
  Usuario, Empresa, Origem, OrigemEmpresa: Integer;
begin
  try
    LerUsuarioEmpresa(Req,Usuario,Empresa);
    Origem:=SoNumeros(Req.ContentFields.Field('ORIGEM').AsString);
    OrigemEmpresa:=SoNumeros(Req.ContentFields.Field('ORIGEMEMPRESA').AsString);
    if OrigemEmpresa=0 then
    OrigemEmpresa:=Empresa; //sem empresa de origem, copia do outro usuario na mesma empresa.
    Obrigatorio(Origem.ToString,'Usuário de origem','0');
    if (Origem=Usuario) and (OrigemEmpresa=Empresa) then
    raise Exception.Create('Escolha outro usuário para copiar os acessos.');
    FormMain.Logar(PrefixLog+'(copiar) de '+Origem.ToString+'/'+OrigemEmpresa.ToString+' para '+Usuario.ToString+'/'+Empresa.ToString);

    DM.TRQuery1.StartTransaction;
    try
      DM.Query1.Close;
      DM.Query1.SQL.Text:='delete from ACESSOS where ACE_USUARIO=:usuario and ACE_EMPRESA=:empresa';
      DM.Query1.ParamByName('usuario').AsInteger:=Usuario;
      DM.Query1.ParamByName('empresa').AsInteger:=Empresa;
      DM.Query1.ExecSQL;

      DM.Query1.SQL.Text:=
        'insert into ACESSOS (ACE_USUARIO, ACE_EMPRESA, ACE_FUNCAO, ACE_ACESSO) '+
        'select cast(:usuario as integer), cast(:empresa as integer), ACE_FUNCAO, ACE_ACESSO from ACESSOS '+
        'where ACE_USUARIO=:origem and ACE_EMPRESA=:origemempresa';
      DM.Query1.ParamByName('usuario').AsInteger:=Usuario;
      DM.Query1.ParamByName('empresa').AsInteger:=Empresa;
      DM.Query1.ParamByName('origem').AsInteger:=Origem;
      DM.Query1.ParamByName('origemempresa').AsInteger:=OrigemEmpresa;
      DM.Query1.ExecSQL;

      DM.TRQuery1.Commit;
    except
      DM.TRQuery1.Rollback;
      raise;
    end;

    Retorno:=TJSONObject.Create;
    Retorno.AddPair('erro','N');
    Retorno.AddPair('msg','Acessos copiados.');
    Result:=Retorno;
  except on ex:Exception do
    Result:=RetornoErro('copiar',ex);
  end;
end;

function Perfil(DM: TDMAngus; Req: THorseRequest): TJSONObject;
var
  Retorno: TJSONObject;
  Usuario, Empresa, CodPerfil: Integer;
begin
  try
    LerUsuarioEmpresa(Req,Usuario,Empresa);
    CodPerfil:=SoNumeros(Req.ContentFields.Field('PERFIL').AsString);
    Obrigatorio(CodPerfil.ToString,'Perfil','0');
    FormMain.Logar(PrefixLog+'(perfil) perfil '+CodPerfil.ToString+' para '+Usuario.ToString+'/'+Empresa.ToString);

    //o perfil tem que ser da mesma empresa.
    DM.Query1.Close;
    DM.Query1.SQL.Text:='select PER_CODIGO from PERFIS where PER_CODIGO=:perfil and PER_EMPRESA=:empresa';
    DM.Query1.ParamByName('perfil').AsInteger:=CodPerfil;
    DM.Query1.ParamByName('empresa').AsInteger:=Empresa;
    DM.Query1.Open;
    if DM.Query1.IsEmpty then
    raise Exception.Create('Perfil não encontrado nesta empresa.');
    DM.Query1.Close;

    //aplicar = copiar os acessos do perfil (mudancas futuras no perfil nao mudam o usuario).
    DM.TRQuery1.StartTransaction;
    try
      DM.Query1.SQL.Text:='delete from ACESSOS where ACE_USUARIO=:usuario and ACE_EMPRESA=:empresa';
      DM.Query1.ParamByName('usuario').AsInteger:=Usuario;
      DM.Query1.ParamByName('empresa').AsInteger:=Empresa;
      DM.Query1.ExecSQL;

      DM.Query1.SQL.Text:=
        'insert into ACESSOS (ACE_USUARIO, ACE_EMPRESA, ACE_FUNCAO, ACE_ACESSO) '+
        'select cast(:usuario as integer), cast(:empresa as integer), PEF_FUNCAO, PEF_ACESSO from PERFISFUNCOES '+
        'where PEF_PERFIL=:perfil';
      DM.Query1.ParamByName('usuario').AsInteger:=Usuario;
      DM.Query1.ParamByName('empresa').AsInteger:=Empresa;
      DM.Query1.ParamByName('perfil').AsInteger:=CodPerfil;
      DM.Query1.ExecSQL;

      DM.TRQuery1.Commit;
    except
      DM.TRQuery1.Rollback;
      raise;
    end;

    Retorno:=TJSONObject.Create;
    Retorno.AddPair('erro','N');
    Retorno.AddPair('msg','Perfil aplicado.');
    Result:=Retorno;
  except on ex:Exception do
    Result:=RetornoErro('perfil',ex);
  end;
end;

//usuarios da empresa, para o "copiar de outro usuario".
function Usuarios(DM: TDMAngus; Req: THorseRequest): TJSONObject;
var
  Retorno: TJSONObject;
  Usuario, Empresa: Integer;
begin
  try
    LerUsuarioEmpresa(Req,Usuario,Empresa);

    DM.Query1.Close;
    DM.Query1.SQL.Text:=
      'select USU_CODIGO, USU_NOME from USUEMP inner join USUARIOS on USE_USUARIO=USU_CODIGO '+
      'where USE_EMPRESA=:empresa and USE_USUARIO<>:usuario order by USU_NOME';
    DM.Query1.ParamByName('usuario').AsInteger:=Usuario;
    DM.Query1.ParamByName('empresa').AsInteger:=Empresa;
    DM.Query1.Open;

    Retorno:=TJSONObject.Create;
    Retorno.AddPair('erro','N');
    Retorno.AddPair('msg',DM.Query1.ToJSONArray);
    DM.Query1.Close;
    Result:=Retorno;
  except on ex:Exception do
    Result:=RetornoErro('usuarios',ex);
  end;
end;

end.
