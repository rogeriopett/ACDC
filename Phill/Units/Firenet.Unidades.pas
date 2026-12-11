//Atualizacoes:
//2026.11.28 - op=relatorio: relatorio UnidadesFast (copiado do Firenet), todos os registros, em PDF base64.
//2026.11.29 - Controle de acessos: funcoes registradas no RegistrarRotas (RegistrarFuncao); listar e localizar ficam livres.
//2026.11.30 - Libera o objeto do GetUserFromToken no fim das funcoes que o usam (vazava memoria a cada chamada).
unit Firenet.Unidades;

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
  PrefixLog='FIRENET.UNIDADES: ';
  Campos='UNI_CODIGO, UNI_DESCRICAO, UNI_DTATUALIZACAO, UNI_DTCADASTRO, UNI_USUARIO';

implementation
uses Acessos, Funcoes, UnidadesFast;

procedure RegistrarRotas;
begin
  THorse.AddCallback(FormMain.Privado()).Post('/firenet/unidades', VerificarOperacao);
  //controle de acessos (Acessos.pas). Livres: listar, localizar e as leituras usadas por outras telas.
  RegistrarFuncao('firenet/unidades','visualizar','Unidades','Visualizar');
  RegistrarFuncao('firenet/unidades','atualizar', 'Unidades','Editar');
  RegistrarFuncao('firenet/unidades','inserir',   'Unidades','Incluir');
  RegistrarFuncao('firenet/unidades','excluir',   'Unidades','Excluir');
  RegistrarFuncao('firenet/unidades','relatorio', 'Unidades','Imprimir');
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
  Pagina, Registros, Skip, UNI_CODIGO: Integer;
  Where, UNI_DESCRICAO: String;
  Listagem: TJSONArray;
  Retorno: TJSONObject;
begin
  try
    Pagina       :=SoNumeros(Req.ContentFields.Field('pagina').AsString);
    UNI_CODIGO   :=SoNumeros(Req.ContentFields.Field('UNI_CODIGO').AsString);
    UNI_DESCRICAO:=San(Req.ContentFields.Field('UNI_DESCRICAO').AsString);
    Where:='';
    if UNI_CODIGO<>0     then Where:=Where+' and UNI_CODIGO='+UNI_CODIGO.ToString;
    if UNI_DESCRICAO<>'' then Where:=Where+' and UNI_DESCRICAO like '+QuotedStr(UNI_DESCRICAO+'%');

    FormMain.Logar(PrefixLog+'(listar) Pagina: '+Pagina.ToString+', CODIGO: '+UNI_CODIGO.ToString+', DESCRICAO: '+UNI_DESCRICAO);

    Registros:=StrToInt(FormMain.Edit2.Text);
    Skip:=Registros * (Pagina - 1);

    DM.Query1.Close;
    DM.Query1.SQL.Clear;
    DM.Query1.SQL.Add('select first('+Registros.ToString+') skip('+Skip.ToString+') '+Campos+' from UNIDADES where 1=1 '+Where+' order by UNI_DESCRICAO');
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
  Retorno, Registro: TJSONObject;
  UNI_CODIGO: String;
begin
  try
    UNI_CODIGO:=San(Req.ContentFields.Field('UNI_CODIGO').AsString);

    FormMain.Logar(PrefixLog+'(visualizar) '+UNI_CODIGO);

    DM.TBUnidades.Close;
    DM.TBUnidades.ParamByName('codigo').AsString:=UNI_CODIGO;
    DM.TBUnidades.Open;
    if DM.TBUnidades.IsEmpty then
    raise Exception.Create('Registro não encontrado.');

    Registro:=DM.TBUnidades.ToJSONObject;
    Retorno:=TJSONObject.Create;
    Retorno.AddPair('erro','N');
    Retorno.AddPair('msg',Registro);
    DM.Query1.Close;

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
  Retorno, Registro, Usuario: TJSONObject;
  Listagem: TJSONArray;
  UNI_CODIGO, UNI_DESCRICAO: String;
begin
  Usuario:=nil;
  try
    UNI_CODIGO:=San(Req.ContentFields.Field('UNI_CODIGO').AsString);
    UNI_DESCRICAO:=San(Req.ContentFields.Field('UNI_DESCRICAO').AsString);

    Obrigatorio(UNI_CODIGO,'Código');
    Obrigatorio(UNI_DESCRICAO,'Descrição');

    Usuario:=GetUserFromToken(Req);

    FormMain.Logar(PrefixLog+'(atualizar) '+UNI_CODIGO);

    DM.TBUnidades.Close;
    DM.TBUnidades.ParamByName('codigo').AsString:=UNI_CODIGO;
    DM.TBUnidades.Open;
    if DM.TBUnidades.IsEmpty then
    raise Exception.Create('Registro não encontrado.');

    DM.TBUnidades.Edit;
    DM.TBUnidadesUNI_ATUALIZAR.Value:='S';
    DM.TBUnidadesUNI_DESCRICAO.Value:=UNI_DESCRICAO;
    DM.TBUnidadesUNI_DTATUALIZACAO.Value:=Date;
    DM.TBUnidadesUNI_HRATUALIZACAO.Value:=Time;
    DM.TBUnidadesUNI_USUARIO.Value:=Usuario.GetValue<String>('USU_APELIDO');
    DM.TBUnidades.Post;

    Registro:=DM.TBUnidades.ToJSONObject;
    Retorno:=TJSONObject.Create;
    Retorno.AddPair('erro','N');
    Retorno.AddPair('msg',Registro);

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
  UNI_CODIGO, UNI_DESCRICAO: String;
begin
  Usuario:=nil;
  try
    UNI_CODIGO:=San(Req.ContentFields.Field('UNI_CODIGO').AsString);
    UNI_DESCRICAO:=San(Req.ContentFields.Field('UNI_DESCRICAO').AsString);

    Obrigatorio(UNI_CODIGO,'Código');
    Obrigatorio(UNI_DESCRICAO,'Descrição');

    Usuario:=GetUserFromToken(Req);

    FormMain.Logar(PrefixLog+'(inserir) ');

    DM.TBUnidades.Open;
    DM.TBUnidades.Insert;
    DM.TBUnidadesUNI_ATUALIZAR.Value:='S';
    DM.TBUnidadesUNI_CODIGO.Value:=UNI_CODIGO;
    DM.TBUnidadesUNI_DESCRICAO.Value:=UNI_DESCRICAO;
    DM.TBUnidadesUNI_DTATUALIZACAO.Value:=Date;
    DM.TBUnidadesUNI_DTCADASTRO.Value:=Date;
    DM.TBUnidadesUNI_HRATUALIZACAO.Value:=Time;
    DM.TBUnidadesUNI_HRCADASTRO.Value:=Time;
    DM.TBUnidadesUNI_USUARIO.Value:=Usuario.GetValue<String>('USU_APELIDO');
    DM.TBUnidades.Post;

    Retorno:=TJSONObject.Create;
    Retorno.AddPair('erro','N');
    Retorno.AddPair('msg',DM.TBUnidades.ToJSONObject);

    DM.TBUnidades.Close;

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
  Retorno: TJSONObject;
  UNI_CODIGO: String;
begin
  try
    UNI_CODIGO:=San(Req.ContentFields.Field('UNI_CODIGO').AsString);
    if UNI_CODIGO='' then
    raise Exception.Create('Código não informado');

    FormMain.Logar(PrefixLog+'(excluir) '+UNI_CODIGO);

    DM.TBUnidades.Close;
    DM.TBUnidades.ParamByName('codigo').AsString:=UNI_CODIGO;
    DM.TBUnidades.Open;
    if DM.TBUnidades.IsEmpty then
    raise Exception.Create('Registro não encontrado.');

    DM.TBUnidades.Delete;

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
  Retorno: TJSONObject;
  UNI_CODIGO: String;
begin
  try
    UNI_CODIGO:=San(Req.ContentFields.Field('UNI_CODIGO').AsString);
    if UNI_CODIGO='' then
    raise Exception.Create('Código não informado');

    FormMain.Logar(PrefixLog+'(localizar) '+UNI_CODIGO);

    DM.Query1.Close;
    DM.Query1.SQL.Clear;
    DM.Query1.SQL.Add('select UNI_CODIGO, UNI_DESCRICAO from UNIDADES where UNI_CODIGO=:codigo');
    DM.Query1.ParamByName('codigo').AsString:=UNI_CODIGO;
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

//###### RELATORIOS #######
function Relatorio(DM: TDMFirenet; Req: THorseRequest): TJSONObject;
var Retorno, Usuario: TJSONObject;
  FormUnidadesFast: TFormUnidadesFast;
begin
  Result:=nil;
  Retorno:=nil;
  Usuario:=nil;
  FormUnidadesFast:=nil;
  try
    FormMain.Logar(PrefixLog+'(relatorio)');

    Usuario:=GetUserFromToken(Req);

    DM.TBEmpresa.Close;
    DM.TBEmpresa.ParamByName('codigo').AsInteger:=1;
    DM.TBEmpresa.Open;

    FormUnidadesFast:=TFormUnidadesFast.Create(nil);
    try
      //conexao da requisicao (a do .dfm aponta para o DM de projeto, que pode ser de outra empresa).
      FormUnidadesFast.TR01.Connection:=DM.FDConnection1;
      FormUnidadesFast.QY01.Connection:=DM.FDConnection1;
      FormUnidadesFast.QY01.Close;
      FormUnidadesFast.QY01.Open;
      FormUnidadesFast.frxReport1.Variables['TITULO'] :=QuotedStr('Unidades de Medida');
      CarregarLogoSVGFast(DM,FormUnidadesFast.frxReport1);
      FormUnidadesFast.frxReport1.Variables['USUARIO']:=QuotedStr(Usuario.GetValue<String>('USU_APELIDO'));
      FormUnidadesFast.frxReport1.Variables['HEADER1']:=QuotedStr(DM.TBEmpresaEMP_NOME.Value);
      FormUnidadesFast.frxReport1.Variables['HEADER2']:=QuotedStr(DM.TBEmpresaEMP_FONE1.Value+' - '+DM.TBEmpresaEMP_EMAIL.Value);
      FormUnidadesFast.frxReport1.Variables['HEADER3']:=QuotedStr(DM.TBEmpresaEMP_CNPJ.Value);

      Retorno:=TJSONObject.Create;
      Retorno.AddPair('erro','N');
      Retorno.AddPair('msg',ExportarRelatorioBase64(FormUnidadesFast.frxReport1,FormUnidadesFast.frxPDFExport1));
      Result:=Retorno;
    finally
      FreeAndNil(FormUnidadesFast);
      if Assigned(Usuario) then FreeAndNil(Usuario);
    end;

  except on ex:Exception do
    begin
      FormMain.Logar(PrefixLog+'(relatorio) exception: '+ex.Message);
      Retorno:=TJSONObject.Create;
      Retorno.AddPair('erro','S');
      Retorno.AddPair('token','valido');
      Retorno.AddPair('msg',ex.Message);
      Result:=Retorno;
    end;
  end;
end;

end.