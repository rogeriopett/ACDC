//Atualizacoes:
//2026.11.30 - Criada a partir do FormRegrasFiscais do Firenet: listar, visualizar, inserir, atualizar, excluir e localizar.
unit Firenet.RegrasFiscais;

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
function RegraJSON(DM: TDMFirenet; Codigo: Integer): TJSONObject;

const
  PrefixLog='FIRENET.REGRASFISCAIS: ';
  Campos='RGF_CODIGO, RGF_DESCRICAO, RGF_CLASSTRIBIBSCBS, RGF_CLASSTRIBIS, RGF_CREDITOPRES, RGF_ALIQCBS, RGF_ALIQIBSUF, RGF_ALIQIBSMUN, RGF_ALIQIS, '+
         'RGF_DTATUALIZACAO, RGF_USUARIO';

implementation
uses Acessos, Funcoes;

procedure RegistrarRotas;
begin
  THorse.AddCallback(FormMain.Privado()).Post('/firenet/regrasfiscais', VerificarOperacao);
  //controle de acessos (Acessos.pas). Livres: listar e localizar (o RegrasFiscaisLoc usa o listar).
  RegistrarFuncao('firenet/regrasfiscais','visualizar','Regras Fiscais','Visualizar');
  RegistrarFuncao('firenet/regrasfiscais','atualizar', 'Regras Fiscais','Editar');
  RegistrarFuncao('firenet/regrasfiscais','inserir',   'Regras Fiscais','Incluir');
  RegistrarFuncao('firenet/regrasfiscais','excluir',   'Regras Fiscais','Excluir');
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
  Pagina, Registros, Skip, RGF_CODIGO: Integer;
  Where, RGF_DESCRICAO: String;
  Retorno: TJSONObject;
begin
  try
    Pagina       :=SoNumeros(Req.ContentFields.Field('pagina').AsString);
    RGF_CODIGO   :=SoNumeros(Req.ContentFields.Field('RGF_CODIGO').AsString);
    RGF_DESCRICAO:=San(Req.ContentFields.Field('RGF_DESCRICAO').AsString);
    Where:='';
    if RGF_CODIGO<>0     then Where:=Where+' and RGF_CODIGO='+RGF_CODIGO.ToString;
    if RGF_DESCRICAO<>'' then Where:=Where+' and RGF_DESCRICAO like '+QuotedStr(RGF_DESCRICAO+'%');

    FormMain.Logar(PrefixLog+'(listar) Pagina: '+Pagina.ToString+', CODIGO: '+RGF_CODIGO.ToString+', DESCRICAO: '+RGF_DESCRICAO);

    Registros:=StrToInt(FormMain.Edit2.Text);
    Skip:=Registros * (Pagina - 1);

    DM.Query1.Close;
    DM.Query1.SQL.Clear;
    DM.Query1.SQL.Add('select first('+Registros.ToString+') skip('+Skip.ToString+') '+Campos+' from REGRASFISCAIS where 1=1 '+Where+' order by RGF_DESCRICAO');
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
  RGF_CODIGO: Integer;
begin
  try
    RGF_CODIGO:=SoNumeros(Req.ContentFields.Field('RGF_CODIGO').AsString);

    FormMain.Logar(PrefixLog+'(visualizar) '+RGF_CODIGO.ToString);

    Retorno:=TJSONObject.Create;
    Retorno.AddPair('erro','N');
    Retorno.AddPair('msg',RegraJSON(DM,RGF_CODIGO));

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
  RGF_CODIGO: Integer;
begin
  Usuario:=nil;
  try
    RGF_CODIGO:=SoNumeros(Req.ContentFields.Field('RGF_CODIGO').AsString);

    Usuario:=GetUserFromToken(Req);

    FormMain.Logar(PrefixLog+'(atualizar) '+RGF_CODIGO.ToString);

    DM.TBRegrasFiscais.Close;
    DM.TBRegrasFiscais.ParamByName('codigo').AsInteger:=RGF_CODIGO;
    DM.TBRegrasFiscais.Open;
    if DM.TBRegrasFiscais.IsEmpty then
    raise Exception.Create('Registro não encontrado.');

    DM.TBRegrasFiscais.Edit;
    GravarCampos(DM,Req,Usuario);
    DM.TBRegrasFiscais.Post;

    Retorno:=TJSONObject.Create;
    Retorno.AddPair('erro','N');
    Retorno.AddPair('msg',RegraJSON(DM,RGF_CODIGO));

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
  FreeAndNil(Usuario); //o GetUserFromToken cria um objeto novo a cada chamada.
end;

function Inserir(DM: TDMFirenet; Req: THorseRequest): TJSONObject;
var
  Retorno, Usuario: TJSONObject;
  RGF_CODIGO: Integer;
begin
  Usuario:=nil;
  try
    Usuario:=GetUserFromToken(Req);

    FormMain.Logar(PrefixLog+'(inserir) ');

    DM.TBRegrasFiscais.Close;
    DM.TBRegrasFiscais.ParamByName('codigo').AsInteger:=-1; //abre vazia so para inserir.
    DM.TBRegrasFiscais.Open;
    DM.TBRegrasFiscais.Insert;
    //igual ao AfterInsert da TBRegrasFiscais do Firenet.
    DM.TBRegrasFiscaisRGF_DTCADASTRO.Value:=Date;
    DM.TBRegrasFiscaisRGF_HRCADASTRO.Value:=Time;
    GravarCampos(DM,Req,Usuario);
    DM.TBRegrasFiscais.Post;
    RGF_CODIGO:=DM.TBRegrasFiscaisRGF_CODIGO.Value; //gerado pelo banco (returning do InsertSQL).

    Retorno:=TJSONObject.Create;
    Retorno.AddPair('erro','N');
    Retorno.AddPair('msg',RegraJSON(DM,RGF_CODIGO));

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
  FreeAndNil(Usuario); //o GetUserFromToken cria um objeto novo a cada chamada.
end;

function Excluir(DM: TDMFirenet; Req: THorseRequest): TJSONObject;
var
  RGF_CODIGO: Integer;
  Retorno: TJSONObject;
begin
  try
    RGF_CODIGO:=SoNumeros(Req.ContentFields.Field('RGF_CODIGO').AsString);
    if RGF_CODIGO=0 then
    raise Exception.Create('Código não informado');

    FormMain.Logar(PrefixLog+'(excluir) '+RGF_CODIGO.ToString);

    DM.TBRegrasFiscais.Close;
    DM.TBRegrasFiscais.ParamByName('codigo').AsInteger:=RGF_CODIGO;
    DM.TBRegrasFiscais.Open;
    if DM.TBRegrasFiscais.IsEmpty then
    raise Exception.Create('Registro não encontrado.');

    DM.TBRegrasFiscais.Delete;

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
  RGF_CODIGO: Integer;
  Retorno: TJSONObject;
begin
  try
    RGF_CODIGO:=SoNumeros(Req.ContentFields.Field('RGF_CODIGO').AsString);
    if RGF_CODIGO=0 then
    raise Exception.Create('Código não informado');

    FormMain.Logar(PrefixLog+'(localizar) '+RGF_CODIGO.ToString);

    DM.Query1.Close;
    DM.Query1.SQL.Clear;
    DM.Query1.SQL.Add('select RGF_CODIGO, RGF_DESCRICAO from REGRASFISCAIS where RGF_CODIGO=:codigo');
    DM.Query1.ParamByName('codigo').AsInteger:=RGF_CODIGO;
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

procedure GravarCampos(DM: TDMFirenet; Req: THorseRequest; Usuario: TJSONObject);
//campos da tela (FormRegrasFiscais) + o BeforePost da TBRegrasFiscais do Firenet (CSTs e auditoria).
//As colunas de classificacao, credito presumido e aliquotas (menos a do IS) sao NOT NULL na tabela.
var
  RGF_DESCRICAO, RGF_CLASSTRIBIBSCBS, RGF_CLASSTRIBIS, RGF_CREDITOPRES: String;
begin
  RGF_DESCRICAO      :=San(Req.ContentFields.Field('RGF_DESCRICAO').AsString);
  RGF_CLASSTRIBIBSCBS:=San(Req.ContentFields.Field('RGF_CLASSTRIBIBSCBS').AsString);
  RGF_CLASSTRIBIS    :=San(Req.ContentFields.Field('RGF_CLASSTRIBIS').AsString);
  RGF_CREDITOPRES    :=Trim(Req.ContentFields.Field('RGF_CREDITOPRES').AsString);

  Obrigatorio(RGF_DESCRICAO,'Descrição');
  Obrigatorio(RGF_CLASSTRIBIBSCBS,'ClassTrib IBS/CBS');
  Obrigatorio(RGF_CLASSTRIBIS,'ClassTrib IS');
  Obrigatorio(RGF_CREDITOPRES,'Crédito Presumido');

  //classificacoes e credito presumido precisam existir (no Firenet, os localizadores nao deixam gravar outro).
  DM.Query1.Close;
  DM.Query1.SQL.Clear;
  DM.Query1.SQL.Add('select count(*) as QTDE from CLASSTRIB where CLT_CODIGO=:codigo');
  DM.Query1.ParamByName('codigo').AsString:=RGF_CLASSTRIBIBSCBS;
  DM.Query1.Open;
  if DM.Query1.FieldByName('QTDE').AsInteger=0 then
  raise Exception.Create('Classificação Tributária IBS/CBS não encontrada.');
  DM.Query1.Close;
  DM.Query1.ParamByName('codigo').AsString:=RGF_CLASSTRIBIS;
  DM.Query1.Open;
  if DM.Query1.FieldByName('QTDE').AsInteger=0 then
  raise Exception.Create('Classificação Tributária IS não encontrada.');
  DM.Query1.Close;
  DM.Query1.SQL.Clear;
  DM.Query1.SQL.Add('select count(*) as QTDE from CREDITOPRES where CPR_CODIGO=:codigo');
  DM.Query1.ParamByName('codigo').AsInteger:=SoNumeros(RGF_CREDITOPRES);
  DM.Query1.Open;
  if DM.Query1.FieldByName('QTDE').AsInteger=0 then
  raise Exception.Create('Crédito Presumido não encontrado.');
  DM.Query1.Close;

  DM.TBRegrasFiscaisRGF_DESCRICAO.Value      :=RGF_DESCRICAO;
  DM.TBRegrasFiscaisRGF_CLASSTRIBIBSCBS.Value:=RGF_CLASSTRIBIBSCBS;
  DM.TBRegrasFiscaisRGF_CLASSTRIBIS.Value    :=RGF_CLASSTRIBIS;
  DM.TBRegrasFiscaisRGF_CREDITOPRES.Value    :=SoNumeros(RGF_CREDITOPRES);
  DM.TBRegrasFiscaisRGF_ALIQCBS.Value        :=Req.ContentFields.Field('RGF_ALIQCBS').AsExtended;
  DM.TBRegrasFiscaisRGF_ALIQIBSUF.Value      :=Req.ContentFields.Field('RGF_ALIQIBSUF').AsExtended;
  DM.TBRegrasFiscaisRGF_ALIQIBSMUN.Value     :=Req.ContentFields.Field('RGF_ALIQIBSMUN').AsExtended;
  DM.TBRegrasFiscaisRGF_ALIQIS.Value         :=Req.ContentFields.Field('RGF_ALIQIS').AsExtended;
  //BeforePost do Firenet: o CST sao os 3 primeiros digitos da classificacao.
  DM.TBRegrasFiscaisRGF_CSTIBSCBS.Value      :=Copy(RGF_CLASSTRIBIBSCBS,1,3);
  DM.TBRegrasFiscaisRGF_CSTIS.Value          :=Copy(RGF_CLASSTRIBIS,1,3);
  DM.TBRegrasFiscaisRGF_DTATUALIZACAO.Value  :=Date;
  DM.TBRegrasFiscaisRGF_HRATUALIZACAO.Value  :=Time;
  DM.TBRegrasFiscaisRGF_USUARIO.Value        :=Usuario.GetValue<String>('USU_APELIDO');
end;

function RegraJSON(DM: TDMFirenet; Codigo: Integer): TJSONObject;
//a regra com os dados da classificacao tributaria (IBS/CBS e IS) e do credito presumido (joins da TBRegrasFiscais).
begin
  DM.TBRegrasFiscais.Close;
  DM.TBRegrasFiscais.ParamByName('codigo').AsInteger:=Codigo;
  DM.TBRegrasFiscais.Open;
  if DM.TBRegrasFiscais.IsEmpty then
  raise Exception.Create('Registro não encontrado.');
  Result:=DM.TBRegrasFiscais.ToJSONObject;
  DM.TBRegrasFiscais.Close;
end;

end.
