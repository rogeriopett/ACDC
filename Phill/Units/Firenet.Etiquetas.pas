//Atualizacoes:
//2026.11.30 - Criada a partir do FormEtiquetas do Firenet: cadastro das etiquetas (comandos da impressora em ETQ_CONTEUDO).
unit Firenet.Etiquetas;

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

const
  PrefixLog='FIRENET.ETIQUETAS: ';
  //sem o ETQ_CONTEUDO (blob), que so vai no visualizar.
  Campos='ETQ_CODIGO, ETQ_DESCRICAO, ETQ_STATUS, ETQ_DTCADASTRO, ETQ_DTATUALIZACAO, ETQ_USUARIO';

implementation
uses Data.DB, Acessos, Funcoes;

procedure GravarCampos(DM: TDMFirenet; Req: THorseRequest; const Apelido: String); forward;

procedure RegistrarRotas;
begin
  THorse.AddCallback(FormMain.Privado()).Post('/firenet/etiquetas', VerificarOperacao);
  //controle de acessos (Acessos.pas). Livres: listar e localizar.
  RegistrarFuncao('firenet/etiquetas','visualizar','Etiquetas','Visualizar');
  RegistrarFuncao('firenet/etiquetas','atualizar', 'Etiquetas','Editar');
  RegistrarFuncao('firenet/etiquetas','inserir',   'Etiquetas','Incluir');
  RegistrarFuncao('firenet/etiquetas','excluir',   'Etiquetas','Excluir');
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
  Pagina, Registros, Skip, ETQ_CODIGO: Integer;
  Where, ETQ_DESCRICAO, ETQ_STATUS: String;
  Retorno: TJSONObject;
begin
  try
    Pagina       :=SoNumeros(Req.ContentFields.Field('pagina').AsString);
    ETQ_CODIGO   :=SoNumeros(Req.ContentFields.Field('ETQ_CODIGO').AsString);
    ETQ_DESCRICAO:=San(Req.ContentFields.Field('ETQ_DESCRICAO').AsString);
    ETQ_STATUS   :=San(Req.ContentFields.Field('ETQ_STATUS').AsString,3);
    Where:='';
    if ETQ_CODIGO<>0     then Where:=Where+' and ETQ_CODIGO='+ETQ_CODIGO.ToString;
    if ETQ_DESCRICAO<>'' then Where:=Where+' and ETQ_DESCRICAO like '+QuotedStr(ETQ_DESCRICAO+'%');
    if ETQ_STATUS<>''    then Where:=Where+' and ETQ_STATUS='+QuotedStr(Copy(ETQ_STATUS,1,1));

    FormMain.Logar(PrefixLog+'(listar) Pagina: '+Pagina.ToString+', CODIGO: '+ETQ_CODIGO.ToString+', DESCRICAO: '+ETQ_DESCRICAO+', STATUS: '+ETQ_STATUS);

    Registros:=StrToInt(FormMain.Edit2.Text);
    Skip:=Registros * (Pagina - 1);

    DM.Query1.Close;
    DM.Query1.SQL.Clear;
    DM.Query1.SQL.Add('select first('+Registros.ToString+') skip('+Skip.ToString+') '+Campos+' from ETIQUETAS where 1=1 '+Where+' order by ETQ_DESCRICAO');
    DM.Query1.Open;
    DM.Query1.FetchAll;

    Retorno:=TJSONObject.Create;
    Retorno.AddPair('erro','N');
    Retorno.AddPair('rpp',FormMain.Edit2.Text);
    Retorno.AddPair('contador',DM.Query1.RecordCount);
    Retorno.AddPair('msg',DM.Query1.ToJSONArray);

    Result:=Retorno;

  except on ex:exception do
    begin
      Retorno:=TJSONObject.Create;
      Retorno.AddPair('erro','S');
      Retorno.AddPair('token','valido');
      Retorno.AddPair('msg',ex.Message);
      Result:=Retorno;
    end;
  end;
end;

function Visualizar(DM: TDMFirenet; Req: THorseRequest): TJSONObject;
var
  Retorno: TJSONObject;
  ETQ_CODIGO: Integer;
begin
  try
    ETQ_CODIGO:=SoNumeros(Req.ContentFields.Field('ETQ_CODIGO').AsString);

    FormMain.Logar(PrefixLog+'(visualizar) '+ETQ_CODIGO.ToString);

    DM.TBEtiquetas.Close;
    DM.TBEtiquetas.ParamByName('codigo').AsInteger:=ETQ_CODIGO;
    DM.TBEtiquetas.Open;
    if DM.TBEtiquetas.IsEmpty then
    raise Exception.Create('Registro não encontrado.');

    Retorno:=TJSONObject.Create;
    Retorno.AddPair('erro','N');
    Retorno.AddPair('msg',DM.TBEtiquetas.ToJSONObject);

    Result:=Retorno;

  except on ex:Exception do
    begin
      Retorno:=TJSONObject.Create;
      Retorno.AddPair('erro','S');
      Retorno.AddPair('token','valido');
      Retorno.AddPair('msg',ex.Message);
      Result:=Retorno;
    end;
  end;
end;

function Atualizar(DM: TDMFirenet; Req: THorseRequest): TJSONObject;
var
  Retorno, Usuario: TJSONObject;
  ETQ_CODIGO: Integer;
begin
  Usuario:=nil;
  try
    ETQ_CODIGO:=SoNumeros(Req.ContentFields.Field('ETQ_CODIGO').AsString);

    Usuario:=GetUserFromToken(Req);

    FormMain.Logar(PrefixLog+'(atualizar) '+ETQ_CODIGO.ToString);

    DM.TBEtiquetas.Close;
    DM.TBEtiquetas.ParamByName('codigo').AsInteger:=ETQ_CODIGO;
    DM.TBEtiquetas.Open;
    if DM.TBEtiquetas.IsEmpty then
    raise Exception.Create('Registro não encontrado.');

    DM.TBEtiquetas.Edit;
    GravarCampos(DM,Req,Usuario.GetValue<String>('USU_APELIDO'));
    DM.TBEtiquetas.Post;

    Retorno:=TJSONObject.Create;
    Retorno.AddPair('erro','N');
    Retorno.AddPair('msg',DM.TBEtiquetas.ToJSONObject);

    Result:=Retorno;

  except on ex:Exception do
    begin
      if DM.TBEtiquetas.State in [dsInsert, dsEdit] then DM.TBEtiquetas.Cancel;
      Retorno:=TJSONObject.Create;
      Retorno.AddPair('erro','S');
      Retorno.AddPair('token','valido');
      Retorno.AddPair('msg',ex.Message);
      Result:=Retorno;
    end;
  end;
  FreeAndNil(Usuario); //o GetUserFromToken cria um objeto novo a cada chamada.
end;

function Inserir(DM: TDMFirenet; Req: THorseRequest): TJSONObject;
var
  Retorno, Usuario: TJSONObject;
begin
  Usuario:=nil;
  try
    Usuario:=GetUserFromToken(Req);

    FormMain.Logar(PrefixLog+'(inserir) ');

    DM.TBEtiquetas.Close;
    DM.TBEtiquetas.ParamByName('codigo').AsInteger:=-1;
    DM.TBEtiquetas.Open;
    DM.TBEtiquetas.Insert;
    //padroes do AfterInsert da TBEtiquetas do Firenet.
    DM.TBEtiquetasETQ_DTCADASTRO.Value:=Date;
    DM.TBEtiquetasETQ_HRCADASTRO.Value:=Time;
    DM.TBEtiquetasETQ_STATUS.Value:='A';
    GravarCampos(DM,Req,Usuario.GetValue<String>('USU_APELIDO'));
    DM.TBEtiquetas.Post;

    Retorno:=TJSONObject.Create;
    Retorno.AddPair('erro','N');
    Retorno.AddPair('msg',DM.TBEtiquetas.ToJSONObject);

    DM.TBEtiquetas.Close;

    Result:=Retorno;

  except on ex:exception do
    begin
      if DM.TBEtiquetas.State in [dsInsert, dsEdit] then DM.TBEtiquetas.Cancel;
      Retorno:=TJSONObject.Create;
      Retorno.AddPair('erro','S');
      Retorno.AddPair('token','valido');
      Retorno.AddPair('msg',ex.Message);
      Result:=Retorno;
    end;
  end;
  FreeAndNil(Usuario); //o GetUserFromToken cria um objeto novo a cada chamada.
end;

function Excluir(DM: TDMFirenet; Req: THorseRequest): TJSONObject;
var
  ETQ_CODIGO: Integer;
  Retorno: TJSONObject;
begin
  try
    ETQ_CODIGO:=SoNumeros(Req.ContentFields.Field('ETQ_CODIGO').AsString);
    if ETQ_CODIGO=0 then
    raise Exception.Create('Código não informado');

    FormMain.Logar(PrefixLog+'(excluir) '+ETQ_CODIGO.ToString);

    DM.TBEtiquetas.Close;
    DM.TBEtiquetas.ParamByName('codigo').AsInteger:=ETQ_CODIGO;
    DM.TBEtiquetas.Open;
    if DM.TBEtiquetas.IsEmpty then
    raise Exception.Create('Registro não encontrado.');

    DM.TBEtiquetas.Delete;

    Retorno:=TJSONObject.Create;
    Retorno.AddPair('erro','N');
    Retorno.AddPair('msg','Registro eliminado com sucesso.');

    Result:=Retorno;

  except on ex:exception do
    begin
      Retorno:=TJSONObject.Create;
      Retorno.AddPair('erro','S');
      Retorno.AddPair('token','valido');
      Retorno.AddPair('msg',ex.Message);
      Result:=Retorno;
    end;
  end;
end;

function Localizar(DM: TDMFirenet; Req: THorseRequest): TJSONObject;
var
  ETQ_CODIGO: Integer;
  Retorno: TJSONObject;
begin
  try
    ETQ_CODIGO:=SoNumeros(Req.ContentFields.Field('ETQ_CODIGO').AsString);
    if ETQ_CODIGO=0 then
    raise Exception.Create('Código não informado');

    FormMain.Logar(PrefixLog+'(localizar) '+ETQ_CODIGO.ToString);

    DM.Query1.Close;
    DM.Query1.SQL.Clear;
    DM.Query1.SQL.Add('select ETQ_CODIGO, ETQ_DESCRICAO, ETQ_STATUS from ETIQUETAS where ETQ_CODIGO=:codigo');
    DM.Query1.ParamByName('codigo').AsInteger:=ETQ_CODIGO;
    DM.Query1.Open;
    if DM.Query1.IsEmpty then
    raise Exception.Create('Registro não localizado.');

    Retorno:=TJSONObject.Create;
    Retorno.AddPair('erro','N');
    Retorno.AddPair('msg',DM.Query1.ToJSONObject);
    Result:=Retorno;

  except on ex:exception do
    begin
      Retorno:=TJSONObject.Create;
      Retorno.AddPair('erro','S');
      Retorno.AddPair('token','valido');
      Retorno.AddPair('msg',ex.Message);
      Result:=Retorno;
    end;
  end;
end;

procedure GravarCampos(DM: TDMFirenet; Req: THorseRequest; const Apelido: String);
//campos digitados + auditoria (o BeforePost da TBEtiquetas do Firenet), com a TBEtiquetas em Insert/Edit.
var
  ETQ_DESCRICAO, ETQ_STATUS: String;
begin
  ETQ_DESCRICAO:=AnsiUpperCase(San(Req.ContentFields.Field('ETQ_DESCRICAO').AsString)); //CharCase=ecUpperCase no Firenet.
  ETQ_STATUS   :=San(Req.ContentFields.Field('ETQ_STATUS').AsString,3);

  Obrigatorio(ETQ_DESCRICAO,'Descrição');
  if Length(ETQ_DESCRICAO)>50 then
  raise Exception.Create('A descrição pode ter até 50 caracteres.');
  if (ETQ_STATUS<>'A') and (ETQ_STATUS<>'I') then
  raise Exception.Create('Status inválido (A=Ativo, I=Inativo).');

  DM.TBEtiquetasETQ_DESCRICAO.Value:=ETQ_DESCRICAO;
  DM.TBEtiquetasETQ_STATUS.Value:=ETQ_STATUS;
  //o conteudo sao os comandos da impressora (PPLA/PPLB/EPL...), com aspas, virgulas e outros simbolos:
  //vai como veio, sem o San, que tiraria esses caracteres. A gravacao e por parametro (TBEtiquetas).
  DM.TBEtiquetasETQ_CONTEUDO.AsString:=Req.ContentFields.Field('ETQ_CONTEUDO').AsString;
  DM.TBEtiquetasETQ_DTATUALIZACAO.Value:=Date;
  DM.TBEtiquetasETQ_HRATUALIZACAO.Value:=Time;
  DM.TBEtiquetasETQ_USUARIO.Value:=Apelido;
end;

end.
