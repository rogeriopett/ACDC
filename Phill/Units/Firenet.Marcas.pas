//Atualizacoes:
//2026.11.28 - op=relatorio: relatorio MarcasFast (copiado do Firenet), todos os registros, em PDF base64.
//2026.11.29 - Controle de acessos: funcoes registradas no RegistrarRotas (RegistrarFuncao); listar e localizar ficam livres.
//2026.11.30 - Libera o objeto do GetUserFromToken no fim das funcoes que o usam (vazava memoria a cada chamada).
unit Firenet.Marcas;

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
  PrefixLog='FIRENET.MARCAS: ';
  Campos='MAR_CODIGO, MAR_DESCRICAO, MAR_DTATUALIZACAO, MAR_DTCADASTRO, MAR_USUARIO';

implementation
uses Acessos, Funcoes, MarcasFast;

procedure RegistrarRotas;
begin
  THorse.AddCallback(FormMain.Privado()).Post('/firenet/marcas', VerificarOperacao);
  //controle de acessos (Acessos.pas). Livres: listar, localizar e as leituras usadas por outras telas.
  RegistrarFuncao('firenet/marcas','visualizar','Marcas','Visualizar');
  RegistrarFuncao('firenet/marcas','atualizar', 'Marcas','Editar');
  RegistrarFuncao('firenet/marcas','inserir',   'Marcas','Incluir');
  RegistrarFuncao('firenet/marcas','excluir',   'Marcas','Excluir');
  RegistrarFuncao('firenet/marcas','relatorio', 'Marcas','Imprimir');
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
  Pagina, Registros, Skip, MAR_CODIGO: Integer;
  Where, MAR_DESCRICAO: String;
  Listagem: TJSONArray;
  Retorno: TJSONObject;
begin
  try
    Pagina       :=SoNumeros(Req.ContentFields.Field('pagina').AsString);
    MAR_CODIGO   :=SoNumeros(Req.ContentFields.Field('MAR_CODIGO').AsString);
    MAR_DESCRICAO:=San(Req.ContentFields.Field('MAR_DESCRICAO').AsString);
    Where:='';
    if MAR_CODIGO<>0     then Where:=Where+' and MAR_CODIGO='+MAR_CODIGO.ToString;
    if MAR_DESCRICAO<>'' then Where:=Where+' and MAR_DESCRICAO like '+QuotedStr(MAR_DESCRICAO+'%');

    FormMain.Logar(PrefixLog+'(listar) Pagina: '+Pagina.ToString+', CODIGO: '+MAR_CODIGO.ToString+', DESCRICAO: '+MAR_DESCRICAO);

    Registros:=StrToInt(FormMain.Edit2.Text);
    Skip:=Registros * (Pagina - 1);

    DM.Query1.Close;
    DM.Query1.SQL.Clear;
    DM.Query1.SQL.Add('select first('+Registros.ToString+') skip('+Skip.ToString+') '+Campos+' from MARCAS where 1=1 '+Where+' order by MAR_DESCRICAO');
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
  MAR_CODIGO: Integer;
begin
  try
    MAR_CODIGO:=SoNumeros(Req.ContentFields.Field('MAR_CODIGO').AsString);

    FormMain.Logar(PrefixLog+'(visualizar) '+MAR_CODIGO.ToString);

    DM.TBMarcas.Close;
    DM.TBMarcas.ParamByName('codigo').AsInteger:=MAR_CODIGO;
    DM.TBMarcas.Open;
    if DM.TBMarcas.IsEmpty then
    raise Exception.Create('Registro não encontrado.');

    Registro:=DM.TBMarcas.ToJSONObject;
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
  MAR_CODIGO: Integer;
  MAR_DESCRICAO: String;
begin
  Usuario:=nil;
  try
    MAR_CODIGO:=SoNumeros(Req.ContentFields.Field('MAR_CODIGO').AsString);
    MAR_DESCRICAO:=San(Req.ContentFields.Field('MAR_DESCRICAO').AsString);

    Obrigatorio(MAR_DESCRICAO,'Descrição');

    Usuario:=GetUserFromToken(Req);

    FormMain.Logar(PrefixLog+'(atualizar) '+MAR_CODIGO.ToString);

    DM.TBMarcas.Close;
    DM.TBMarcas.ParamByName('codigo').AsInteger:=MAR_CODIGO;
    DM.TBMarcas.Open;
    if DM.TBMarcas.IsEmpty then
    raise Exception.Create('Registro não encontrado.');

    DM.TBMarcas.Edit;
    DM.TBMarcasMAR_DESCRICAO.Value:=MAR_DESCRICAO;
    DM.TBMarcasMAR_DTATUALIZACAO.Value:=Date;
    DM.TBMarcasMAR_HRATUALIZACAO.Value:=Time;
    DM.TBMarcasMAR_USUARIO.Value:=Usuario.GetValue<String>('USU_APELIDO');
    DM.TBMarcas.Post;

    Registro:=DM.TBMarcas.ToJSONObject;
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
  MAR_DESCRICAO: String;
  Retorno, Usuario: TJSONObject;
begin
  Usuario:=nil;
  try
    MAR_DESCRICAO:=San(Req.ContentFields.Field('MAR_DESCRICAO').AsString);

    Obrigatorio(MAR_DESCRICAO,'Descrição');

    Usuario:=GetUserFromToken(Req);

    FormMain.Logar(PrefixLog+'(inserir) ');

    DM.TBMarcas.Open;
    DM.TBMarcas.Insert;
    DM.TBMarcasMAR_DESCRICAO.Value:=MAR_DESCRICAO;
    DM.TBMarcasMAR_DTATUALIZACAO.Value:=Date;
    DM.TBMarcasMAR_DTCADASTRO.Value:=Date;
    DM.TBMarcasMAR_HRATUALIZACAO.Value:=Time;
    DM.TBMarcasMAR_HRCADASTRO.Value:=Time;
    DM.TBMarcasMAR_USUARIO.Value:=Usuario.GetValue<String>('USU_APELIDO');
    DM.TBMarcas.Post;

    Retorno:=TJSONObject.Create;
    Retorno.AddPair('erro','N');
    Retorno.AddPair('msg',DM.TBMarcas.ToJSONObject);

    DM.TBMarcas.Close;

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
  MAR_CODIGO: Integer;
  Retorno: TJSONObject;
begin
  try
    MAR_CODIGO:=SoNumeros(Req.ContentFields.Field('MAR_CODIGO').AsString);
    if MAR_CODIGO=0 then
    raise Exception.Create('Código não informado');

    FormMain.Logar(PrefixLog+'(excluir) '+MAR_CODIGO.ToString);

    DM.TBMarcas.Close;
    DM.TBMarcas.ParamByName('codigo').AsInteger:=MAR_CODIGO;
    DM.TBMarcas.Open;
    if DM.TBMarcas.IsEmpty then
    raise Exception.Create('Registro não encontrado.');

    DM.TBMarcas.Delete;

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
  MAR_CODIGO: Integer;
  Retorno: TJSONObject;
begin
  try
    MAR_CODIGO:=Req.ContentFields.Field('MAR_CODIGO').AsInteger;
    if MAR_CODIGO.ToString='0' then
    raise Exception.Create('Código não informado');

    FormMain.Logar(PrefixLog+'(localizar) '+MAR_CODIGO.ToString);

    DM.Query1.Close;
    DM.Query1.SQL.Clear;
    DM.Query1.SQL.Add('select MAR_CODIGO, MAR_DESCRICAO from MARCAS where MAR_CODIGO=:codigo');
    DM.Query1.ParamByName('codigo').AsInteger:=MAR_CODIGO;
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
  FormMarcasFast: TFormMarcasFast;
begin
  Result:=nil;
  Retorno:=nil;
  Usuario:=nil;
  FormMarcasFast:=nil;
  try
    FormMain.Logar(PrefixLog+'(relatorio)');

    Usuario:=GetUserFromToken(Req);

    DM.TBEmpresa.Close;
    DM.TBEmpresa.ParamByName('codigo').AsInteger:=1;
    DM.TBEmpresa.Open;

    FormMarcasFast:=TFormMarcasFast.Create(nil);
    try
      //conexao da requisicao (a do .dfm aponta para o DM de projeto, que pode ser de outra empresa).
      FormMarcasFast.TR01.Connection:=DM.FDConnection1;
      FormMarcasFast.QY01.Connection:=DM.FDConnection1;
      FormMarcasFast.QY01.Close;
      FormMarcasFast.QY01.Open;
      FormMarcasFast.frxReport1.Variables['TITULO'] :=QuotedStr('Marcas');
      CarregarLogoSVGFast(DM,FormMarcasFast.frxReport1);
      FormMarcasFast.frxReport1.Variables['USUARIO']:=QuotedStr(Usuario.GetValue<String>('USU_APELIDO'));
      FormMarcasFast.frxReport1.Variables['HEADER1']:=QuotedStr(DM.TBEmpresaEMP_NOME.Value);
      FormMarcasFast.frxReport1.Variables['HEADER2']:=QuotedStr(DM.TBEmpresaEMP_FONE1.Value+' - '+DM.TBEmpresaEMP_EMAIL.Value);
      FormMarcasFast.frxReport1.Variables['HEADER3']:=QuotedStr(DM.TBEmpresaEMP_CNPJ.Value);

      Retorno:=TJSONObject.Create;
      Retorno.AddPair('erro','N');
      Retorno.AddPair('msg',ExportarRelatorioBase64(FormMarcasFast.frxReport1,FormMarcasFast.frxPDFExport1));
      Result:=Retorno;
    finally
      FreeAndNil(FormMarcasFast);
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