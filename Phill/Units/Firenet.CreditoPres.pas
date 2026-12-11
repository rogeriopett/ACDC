//Atualizacoes:
//2026.11.30 - Criada para o CreditoPresLoc do Angus (cadastro de regras fiscais): listar e localizar os creditos presumidos (CREDITOPRES).
//2026.11.30 - Cadastro do FormCreditoPresumido do Firenet: visualizar, inserir, atualizar e excluir (TBCreditoPres).
unit Firenet.CreditoPres;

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
procedure AbrirCreditoPres(DM: TDMFirenet; Codigo: Integer);
function CodigoReq(Req: THorseRequest): Integer;
function Erro(const Msg: String): TJSONObject;

const
  PrefixLog='FIRENET.CREDITOPRES: ';
  Campos='CPR_CODIGO, CPR_DESCRICAO, CPR_CBS, CPR_IBS, CPR_APROPRIADFE, CPR_APROPRIAEVENTO, CPR_DEDUZTOTAL, CPR_DTATUALIZACAO, CPR_USUARIO';
  //campos S/N da tela (FormCreditoPresumido). O AfterInsert do Firenet grava 'S' em todos.
  CamposSN: array[0..4] of String = ('CPR_APROPRIADFE','CPR_APROPRIAEVENTO','CPR_DEDUZTOTAL','CPR_IBS','CPR_CBS');

implementation
uses Acessos, Funcoes;

procedure RegistrarRotas;
begin
  THorse.AddCallback(FormMain.Privado()).Post('/firenet/creditopres', VerificarOperacao);
  //controle de acessos (Acessos.pas). Livres: listar e localizar (CreditoPresLoc).
  RegistrarFuncao('firenet/creditopres','visualizar','Crédito Presumido','Visualizar');
  RegistrarFuncao('firenet/creditopres','atualizar', 'Crédito Presumido','Editar');
  RegistrarFuncao('firenet/creditopres','inserir',   'Crédito Presumido','Incluir');
  RegistrarFuncao('firenet/creditopres','excluir',   'Crédito Presumido','Excluir');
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
  Where, CPR_CODIGO, CPR_DESCRICAO: String;
  Retorno: TJSONObject;
begin
  try
    Pagina       :=SoNumeros(Req.ContentFields.Field('pagina').AsString);
    CPR_CODIGO   :=Trim(Req.ContentFields.Field('CPR_CODIGO').AsString);
    CPR_DESCRICAO:=San(Req.ContentFields.Field('CPR_DESCRICAO').AsString);
    Where:='';
    if CPR_CODIGO<>''    then Where:=Where+' and CPR_CODIGO='+SoNumeros(CPR_CODIGO).ToString;
    if CPR_DESCRICAO<>'' then Where:=Where+' and CPR_DESCRICAO containing '+QuotedStr(CPR_DESCRICAO);

    FormMain.Logar(PrefixLog+'(listar) Pagina: '+Pagina.ToString+', CODIGO: '+CPR_CODIGO+', DESCRICAO: '+CPR_DESCRICAO);

    Registros:=StrToInt(FormMain.Edit2.Text);
    Skip:=Registros * (Pagina - 1);

    DM.Query1.Close;
    DM.Query1.SQL.Clear;
    DM.Query1.SQL.Add('select first('+Registros.ToString+') skip('+Skip.ToString+') '+Campos+' from CREDITOPRES where 1=1 '+Where+' order by CPR_CODIGO');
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
  CPR_CODIGO: Integer;
begin
  try
    CPR_CODIGO:=CodigoReq(Req);

    FormMain.Logar(PrefixLog+'(visualizar) '+CPR_CODIGO.ToString);

    AbrirCreditoPres(DM,CPR_CODIGO);

    Retorno:=TJSONObject.Create;
    Retorno.AddPair('erro','N');
    Retorno.AddPair('msg',DM.TBCreditoPres.ToJSONObject);
    DM.TBCreditoPres.Close;

    Result:=Retorno;

  except on ex:Exception do
    Result:=Erro(ex.Message);
  end;
end;

function Atualizar(DM: TDMFirenet; Req: THorseRequest): TJSONObject;
var
  Retorno, Usuario: TJSONObject;
  CPR_CODIGO: Integer;
begin
  Usuario:=nil;
  try
    CPR_CODIGO:=CodigoReq(Req);

    Usuario:=GetUserFromToken(Req);

    FormMain.Logar(PrefixLog+'(atualizar) '+CPR_CODIGO.ToString);

    AbrirCreditoPres(DM,CPR_CODIGO);

    DM.TBCreditoPres.Edit;
    GravarCampos(DM,Req,Usuario);
    DM.TBCreditoPres.Post;

    Retorno:=TJSONObject.Create;
    Retorno.AddPair('erro','N');
    Retorno.AddPair('msg',DM.TBCreditoPres.ToJSONObject);
    DM.TBCreditoPres.Close;

    Result:=Retorno;

  except on ex:Exception do
    Result:=Erro(ex.Message);
  end;
  FreeAndNil(Usuario); //o GetUserFromToken cria um objeto novo a cada chamada.
end;

function Inserir(DM: TDMFirenet; Req: THorseRequest): TJSONObject;
var
  Retorno, Usuario: TJSONObject;
  CPR_CODIGO, i: Integer;
begin
  Usuario:=nil;
  try
    //o codigo e digitado (tabela de credito presumido da reforma); nao tem generator.
    CPR_CODIGO:=CodigoReq(Req);

    Usuario:=GetUserFromToken(Req);

    FormMain.Logar(PrefixLog+'(inserir) '+CPR_CODIGO.ToString);

    DM.TBCreditoPres.Close;
    DM.TBCreditoPres.ParamByName('codigo').AsInteger:=CPR_CODIGO;
    DM.TBCreditoPres.Open;
    if not DM.TBCreditoPres.IsEmpty then
    raise Exception.Create('Já existe um crédito presumido com o código '+CPR_CODIGO.ToString+'.');

    DM.TBCreditoPres.Insert;
    //igual ao AfterInsert da TBCreditoPres do Firenet.
    DM.TBCreditoPresCPR_CODIGO.Value:=CPR_CODIGO;
    for i:=Low(CamposSN) to High(CamposSN) do
    DM.TBCreditoPres.FieldByName(CamposSN[i]).AsString:='S';
    DM.TBCreditoPresCPR_DTCADASTRO.Value:=Date;
    DM.TBCreditoPresCPR_HRCADASTRO.Value:=Time;
    GravarCampos(DM,Req,Usuario);
    DM.TBCreditoPres.Post;

    Retorno:=TJSONObject.Create;
    Retorno.AddPair('erro','N');
    Retorno.AddPair('msg',DM.TBCreditoPres.ToJSONObject);
    DM.TBCreditoPres.Close;

    Result:=Retorno;

  except on ex:exception do
    Result:=Erro(ex.Message);
  end;
  FreeAndNil(Usuario); //o GetUserFromToken cria um objeto novo a cada chamada.
end;

function Excluir(DM: TDMFirenet; Req: THorseRequest): TJSONObject;
var
  CPR_CODIGO: Integer;
  Retorno: TJSONObject;
begin
  try
    CPR_CODIGO:=CodigoReq(Req);

    FormMain.Logar(PrefixLog+'(excluir) '+CPR_CODIGO.ToString);

    AbrirCreditoPres(DM,CPR_CODIGO);
    DM.TBCreditoPres.Delete;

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
  CPR_CODIGO: Integer;
  Retorno: TJSONObject;
begin
  try
    CPR_CODIGO:=CodigoReq(Req);

    FormMain.Logar(PrefixLog+'(localizar) '+CPR_CODIGO.ToString);

    DM.Query1.Close;
    DM.Query1.SQL.Clear;
    DM.Query1.SQL.Add('select '+Campos+' from CREDITOPRES where CPR_CODIGO=:codigo');
    DM.Query1.ParamByName('codigo').AsInteger:=CPR_CODIGO;
    DM.Query1.Open;
    if DM.Query1.IsEmpty then
    raise Exception.Create('Crédito Presumido não encontrado.');

    Retorno:=TJSONObject.Create;
    Retorno.AddPair('erro','N');
    Retorno.AddPair('msg',DM.Query1.ToJSONObject);
    Result:=Retorno;

  except on ex:exception do
    Result:=Erro(ex.Message);
  end;
end;

procedure GravarCampos(DM: TDMFirenet; Req: THorseRequest; Usuario: TJSONObject);
//campos da tela (FormCreditoPresumido) + o BeforePost da TBCreditoPres do Firenet (auditoria). O codigo nao muda na edicao.
var
  CPR_DESCRICAO, Valor: String;
  i: Integer;
begin
  CPR_DESCRICAO:=San(Req.ContentFields.Field('CPR_DESCRICAO').AsString);
  Obrigatorio(CPR_DESCRICAO,'Descrição');

  DM.TBCreditoPresCPR_DESCRICAO.Value:=CPR_DESCRICAO;
  //S/N: so grava S ou N (vazio mantem o valor atual).
  for i:=Low(CamposSN) to High(CamposSN) do
  begin
    Valor:=UpperCase(Trim(Req.ContentFields.Field(CamposSN[i]).AsString));
    if (Valor='S') or (Valor='N') then
    DM.TBCreditoPres.FieldByName(CamposSN[i]).AsString:=Valor;
  end;
  DM.TBCreditoPresCPR_DTATUALIZACAO.Value:=Date;
  DM.TBCreditoPresCPR_HRATUALIZACAO.Value:=Time;
  DM.TBCreditoPresCPR_USUARIO.Value:=Usuario.GetValue<String>('USU_APELIDO');
end;

procedure AbrirCreditoPres(DM: TDMFirenet; Codigo: Integer);
begin
  DM.TBCreditoPres.Close;
  DM.TBCreditoPres.ParamByName('codigo').AsInteger:=Codigo;
  DM.TBCreditoPres.Open;
  if DM.TBCreditoPres.IsEmpty then
  raise Exception.Create('Registro não encontrado.');
end;

function CodigoReq(Req: THorseRequest): Integer;
//o codigo 0 e valido; so o vazio e "nao informado".
begin
  if Trim(Req.ContentFields.Field('CPR_CODIGO').AsString)='' then
  raise Exception.Create('Código não informado');
  Result:=SoNumeros(Req.ContentFields.Field('CPR_CODIGO').AsString);
end;

function Erro(const Msg: String): TJSONObject;
begin
  Result:=TJSONObject.Create;
  Result.AddPair('erro','S');
  Result.AddPair('token','valido');
  Result.AddPair('msg',Msg);
end;

end.
