//Atualizacoes:
//2026.11.29 - Criado: perfis de acesso de cada empresa (PERFIS/PERFISFUNCOES), aplicados aos usuarios pelo /admin/acessos (op=perfil).
unit Admin.Perfis;

interface

uses Horse, System.JSON, System.SysUtils, DataSet.Serialize, Main, DataModAngus;

procedure RegistrarRotas;
procedure VerificarOperacao(Req: THorseRequest; Res: THorseResponse; Next: TProc);

function Listar(DM: TDMAngus; Req: THorseRequest): TJSONObject;
function Visualizar(DM: TDMAngus; Req: THorseRequest): TJSONObject;
function Inserir(DM: TDMAngus; Req: THorseRequest): TJSONObject;
function Atualizar(DM: TDMAngus; Req: THorseRequest): TJSONObject;
function Excluir(DM: TDMAngus; Req: THorseRequest): TJSONObject;
function ListarFuncoes(DM: TDMAngus; Req: THorseRequest): TJSONObject;
function Acesso(DM: TDMAngus; Req: THorseRequest): TJSONObject;
function Todos(DM: TDMAngus; Req: THorseRequest): TJSONObject;

const
  PrefixLog='ADMIN.PERFIS: ';
  Campos='PER_CODIGO, PER_EMPRESA, PER_DESCRICAO, PER_STATUS, PER_USUARIO, PER_DTCADASTRO, PER_HRCADASTRO, PER_DTATUALIZACAO, PER_HRATUALIZACAO';

implementation
uses Acessos, Funcoes, System.StrUtils;

procedure RegistrarRotas;
begin
  THorse.AddCallback(FormMain.Privado()).Post('/admin/perfis', VerificarOperacao);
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

      if Operacao='listar'     then Res.Send( Listar(DM,Req)     ).Status(200) else
      if Operacao='visualizar' then Res.Send( Visualizar(DM,Req) ).Status(200) else
      if Operacao='inserir'    then Res.Send( Inserir(DM,Req)    ).Status(200) else
      if Operacao='atualizar'  then Res.Send( Atualizar(DM,Req)  ).Status(200) else
      if Operacao='excluir'    then Res.Send( Excluir(DM,Req)    ).Status(200) else
      if Operacao='funcoes'    then Res.Send( ListarFuncoes(DM,Req)).Status(200) else
      if Operacao='acesso'     then Res.Send( Acesso(DM,Req)     ).Status(200) else
      if Operacao='todos'      then Res.Send( Todos(DM,Req)      ).Status(200) else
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

function ApelidoToken(Req: THorseRequest): String;
var Usuario: TJSONObject;
begin
  Result:='';
  Usuario:=GetUserFromToken(Req);
  try
    if Assigned(Usuario) then
    Usuario.TryGetValue<String>('USU_APELIDO',Result);
  finally
    FreeAndNil(Usuario);
  end;
end;

function Listar(DM: TDMAngus; Req: THorseRequest): TJSONObject;
var
  Retorno: TJSONObject;
  Empresa: Integer;
begin
  try
    Empresa:=SoNumeros(Req.ContentFields.Field('EMPRESA').AsString);
    Obrigatorio(Empresa.ToString,'Empresa','0');
    FormMain.Logar(PrefixLog+'(listar) empresa '+Empresa.ToString);

    DM.Query1.Close;
    DM.Query1.SQL.Text:='select '+Campos+' from PERFIS where PER_EMPRESA=:empresa order by PER_DESCRICAO';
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

function Visualizar(DM: TDMAngus; Req: THorseRequest): TJSONObject;
var
  Retorno: TJSONObject;
  Codigo: Integer;
begin
  try
    Codigo:=SoNumeros(Req.ContentFields.Field('PER_CODIGO').AsString);
    Obrigatorio(Codigo.ToString,'Perfil','0');

    DM.Query1.Close;
    DM.Query1.SQL.Text:='select '+Campos+', EMP_NOME from PERFIS left join EMPRESAS on PER_EMPRESA=EMP_CODIGO where PER_CODIGO=:codigo';
    DM.Query1.ParamByName('codigo').AsInteger:=Codigo;
    DM.Query1.Open;
    if DM.Query1.IsEmpty then
    raise Exception.Create('Perfil não encontrado.');

    Retorno:=TJSONObject.Create;
    Retorno.AddPair('erro','N');
    Retorno.AddPair('msg',DM.Query1.ToJSONObject);
    DM.Query1.Close;
    Result:=Retorno;
  except on ex:Exception do
    Result:=RetornoErro('visualizar',ex);
  end;
end;

function Inserir(DM: TDMAngus; Req: THorseRequest): TJSONObject;
var
  Retorno: TJSONObject;
  Empresa, Codigo: Integer;
  Descricao: String;
begin
  try
    Empresa:=SoNumeros(Req.ContentFields.Field('PER_EMPRESA').AsString);
    Descricao:=San(Req.ContentFields.Field('PER_DESCRICAO').AsString);
    Obrigatorio(Empresa.ToString,'Empresa','0');
    Obrigatorio(Descricao,'Descrição');
    FormMain.Logar(PrefixLog+'(inserir) empresa '+Empresa.ToString+': '+Descricao);

    DM.Query1.Close;
    DM.Query1.SQL.Text:='select gen_id(GEN_PERFIS,1) as CODIGO from RDB$DATABASE';
    DM.Query1.Open;
    Codigo:=DM.Query1.FieldByName('CODIGO').AsInteger;
    DM.Query1.Close;

    DM.Query1.SQL.Text:=
      'insert into PERFIS (PER_CODIGO, PER_EMPRESA, PER_DESCRICAO, PER_STATUS, PER_USUARIO, '+
      'PER_DTCADASTRO, PER_HRCADASTRO, PER_DTATUALIZACAO, PER_HRATUALIZACAO) '+
      'values (:codigo, :empresa, :descricao, ''A'', :usuario, :data, :hora, :data, :hora)';
    DM.Query1.ParamByName('codigo').AsInteger:=Codigo;
    DM.Query1.ParamByName('empresa').AsInteger:=Empresa;
    DM.Query1.ParamByName('descricao').AsString:=Descricao;
    DM.Query1.ParamByName('usuario').AsString:=ApelidoToken(Req);
    DM.Query1.ParamByName('data').AsDate:=Date;
    DM.Query1.ParamByName('hora').AsTime:=Time;
    DM.Query1.ExecSQL;

    Retorno:=TJSONObject.Create;
    Retorno.AddPair('erro','N');
    Retorno.AddPair('msg',TJSONObject.Create.AddPair('PER_CODIGO',TJSONNumber.Create(Codigo)));
    Result:=Retorno;
  except on ex:Exception do
    Result:=RetornoErro('inserir',ex);
  end;
end;

function Atualizar(DM: TDMAngus; Req: THorseRequest): TJSONObject;
var
  Retorno: TJSONObject;
  Codigo: Integer;
  Descricao, Status: String;
begin
  try
    Codigo:=SoNumeros(Req.ContentFields.Field('PER_CODIGO').AsString);
    Descricao:=San(Req.ContentFields.Field('PER_DESCRICAO').AsString);
    Status:=IfThen(San(Req.ContentFields.Field('PER_STATUS').AsString)='I','I','A');
    Obrigatorio(Codigo.ToString,'Perfil','0');
    Obrigatorio(Descricao,'Descrição');
    FormMain.Logar(PrefixLog+'(atualizar) perfil '+Codigo.ToString+': '+Descricao);

    DM.Query1.Close;
    DM.Query1.SQL.Text:=
      'update PERFIS set PER_DESCRICAO=:descricao, PER_STATUS=:status, PER_USUARIO=:usuario, '+
      'PER_DTATUALIZACAO=:data, PER_HRATUALIZACAO=:hora where PER_CODIGO=:codigo';
    DM.Query1.ParamByName('descricao').AsString:=Descricao;
    DM.Query1.ParamByName('status').AsString:=Status;
    DM.Query1.ParamByName('usuario').AsString:=ApelidoToken(Req);
    DM.Query1.ParamByName('data').AsDate:=Date;
    DM.Query1.ParamByName('hora').AsTime:=Time;
    DM.Query1.ParamByName('codigo').AsInteger:=Codigo;
    DM.Query1.ExecSQL;
    if DM.Query1.RowsAffected=0 then
    raise Exception.Create('Perfil não encontrado.');

    Retorno:=TJSONObject.Create;
    Retorno.AddPair('erro','N');
    Retorno.AddPair('msg','Perfil atualizado.');
    Result:=Retorno;
  except on ex:Exception do
    Result:=RetornoErro('atualizar',ex);
  end;
end;

function Excluir(DM: TDMAngus; Req: THorseRequest): TJSONObject;
var
  Retorno: TJSONObject;
  Codigo: Integer;
begin
  try
    Codigo:=SoNumeros(Req.ContentFields.Field('PER_CODIGO').AsString);
    Obrigatorio(Codigo.ToString,'Perfil','0');
    FormMain.Logar(PrefixLog+'(excluir) perfil '+Codigo.ToString);

    //as funcoes do perfil saem junto (FK com cascade). Os usuarios que ja receberam o perfil nao mudam.
    DM.Query1.Close;
    DM.Query1.SQL.Text:='delete from PERFIS where PER_CODIGO=:codigo';
    DM.Query1.ParamByName('codigo').AsInteger:=Codigo;
    DM.Query1.ExecSQL;
    if DM.Query1.RowsAffected=0 then
    raise Exception.Create('Perfil não encontrado.');

    Retorno:=TJSONObject.Create;
    Retorno.AddPair('erro','N');
    Retorno.AddPair('msg','Perfil excluído.');
    Result:=Retorno;
  except on ex:Exception do
    Result:=RetornoErro('excluir',ex);
  end;
end;

function ListarFuncoes(DM: TDMAngus; Req: THorseRequest): TJSONObject;
var
  Retorno: TJSONObject;
  Codigo: Integer;
begin
  try
    Codigo:=SoNumeros(Req.ContentFields.Field('PER_CODIGO').AsString);
    Obrigatorio(Codigo.ToString,'Perfil','0');

    DM.Query1.Close;
    DM.Query1.SQL.Text:=
      'select FUN_CODIGO, FUN_TELA, FUN_DESCRICAO, FUN_ROTA, FUN_OP, coalesce(PEF_ACESSO,''N'') as ACESSO from FUNCOES '+
      'left join PERFISFUNCOES on PEF_FUNCAO=FUN_CODIGO and PEF_PERFIL=:perfil '+
      'where FUN_STATUS=''A'' order by FUN_TELA, FUN_DESCRICAO';
    DM.Query1.ParamByName('perfil').AsInteger:=Codigo;
    DM.Query1.Open;

    Retorno:=TJSONObject.Create;
    Retorno.AddPair('erro','N');
    Retorno.AddPair('msg',DM.Query1.ToJSONArray);
    DM.Query1.Close;
    Result:=Retorno;
  except on ex:Exception do
    Result:=RetornoErro('funcoes',ex);
  end;
end;

function Acesso(DM: TDMAngus; Req: THorseRequest): TJSONObject;
var
  Retorno: TJSONObject;
  Codigo, Funcao: Integer;
  Valor: String;
begin
  try
    Codigo:=SoNumeros(Req.ContentFields.Field('PER_CODIGO').AsString);
    Funcao:=SoNumeros(Req.ContentFields.Field('FUNCAO').AsString);
    Valor:=IfThen(San(Req.ContentFields.Field('ACESSO').AsString)='S','S','N');
    Obrigatorio(Codigo.ToString,'Perfil','0');
    Obrigatorio(Funcao.ToString,'Função','0');
    FormMain.Logar(PrefixLog+'(acesso) perfil '+Codigo.ToString+', funcao '+Funcao.ToString+' = '+Valor);

    DM.Query1.Close;
    DM.Query1.SQL.Text:=
      'update or insert into PERFISFUNCOES (PEF_PERFIL, PEF_FUNCAO, PEF_ACESSO) '+
      'values (:perfil, :funcao, :acesso) matching (PEF_PERFIL, PEF_FUNCAO)';
    DM.Query1.ParamByName('perfil').AsInteger:=Codigo;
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
  Codigo: Integer;
  Valor: String;
begin
  try
    Codigo:=SoNumeros(Req.ContentFields.Field('PER_CODIGO').AsString);
    Valor:=IfThen(San(Req.ContentFields.Field('ACESSO').AsString)='S','S','N');
    Obrigatorio(Codigo.ToString,'Perfil','0');
    FormMain.Logar(PrefixLog+'(todos) perfil '+Codigo.ToString+' = '+Valor);

    DM.TRQuery1.StartTransaction;
    try
      DM.Query1.Close;
      DM.Query1.SQL.Text:='delete from PERFISFUNCOES where PEF_PERFIL=:perfil';
      DM.Query1.ParamByName('perfil').AsInteger:=Codigo;
      DM.Query1.ExecSQL;

      DM.Query1.SQL.Text:=
        'insert into PERFISFUNCOES (PEF_PERFIL, PEF_FUNCAO, PEF_ACESSO) '+
        'select cast(:perfil as integer), FUN_CODIGO, cast(:acesso as varchar(1)) from FUNCOES';
      DM.Query1.ParamByName('perfil').AsInteger:=Codigo;
      DM.Query1.ParamByName('acesso').AsString:=Valor;
      DM.Query1.ExecSQL;

      DM.TRQuery1.Commit;
    except
      DM.TRQuery1.Rollback;
      raise;
    end;

    Retorno:=TJSONObject.Create;
    Retorno.AddPair('erro','N');
    Retorno.AddPair('msg',IfThen(Valor='S','Todas as funções do perfil foram liberadas.','Todas as funções do perfil foram bloqueadas.'));
    Result:=Retorno;
  except on ex:Exception do
    Result:=RetornoErro('todos',ex);
  end;
end;

end.
