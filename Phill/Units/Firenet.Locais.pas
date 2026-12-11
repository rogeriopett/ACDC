//Atualizacoes:
//2026.11.28 - op=relatorio: relatorio LocaisFast (copiado do Firenet), todos os registros, em PDF base64.
//2026.11.29 - Controle de acessos: funcoes registradas no RegistrarRotas (RegistrarFuncao); listar e localizar ficam livres.
//2026.11.30 - Libera o objeto do GetUserFromToken no fim das funcoes que o usam (vazava memoria a cada chamada).
unit Firenet.Locais;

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
  PrefixLog='FIRENET.LOCAIS: ';
  Campos='*';

implementation
uses Acessos, Funcoes, LocaisFast;

procedure RegistrarRotas;
begin
  THorse.AddCallback(FormMain.Privado()).Post('/firenet/locais', VerificarOperacao);
  //controle de acessos (Acessos.pas). Livres: listar, localizar e as leituras usadas por outras telas.
  RegistrarFuncao('firenet/locais','visualizar','Locais','Visualizar');
  RegistrarFuncao('firenet/locais','atualizar', 'Locais','Editar');
  RegistrarFuncao('firenet/locais','inserir',   'Locais','Incluir');
  RegistrarFuncao('firenet/locais','excluir',   'Locais','Excluir');
  RegistrarFuncao('firenet/locais','relatorio', 'Locais','Imprimir');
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
  end;end;

function Listar(DM: TDMFirenet; Req: THorseRequest): TJSONObject;
var
  Pagina, Registros, Skip, LCA_CODIGO: Integer;
  Where, LCA_DESCRICAO: String;
  Listagem: TJSONArray;
  Retorno: TJSONObject;
begin
  try
    Pagina       :=SoNumeros(Req.ContentFields.Field('pagina').AsString);
    LCA_CODIGO   :=SoNumeros(Req.ContentFields.Field('LCA_CODIGO').AsString);
    LCA_DESCRICAO:=San(Req.ContentFields.Field('LCA_DESCRICAO').AsString);
    Where:='';
    if LCA_CODIGO<>0     then Where:=Where+' and LCA_CODIGO='+LCA_CODIGO.ToString;
    if LCA_DESCRICAO<>'' then Where:=Where+' and LCA_DESCRICAO like '+QuotedStr(LCA_DESCRICAO+'%');

    FormMain.Logar(PrefixLog+'(listar) Pagina: '+Pagina.ToString+', CODIGO: '+LCA_CODIGO.ToString+', DESCRICAO: '+LCA_DESCRICAO);

    Registros:=StrToInt(FormMain.Edit2.Text);
    Skip:=Registros * (Pagina - 1);

    DM.Query1.Close;
    DM.Query1.SQL.Clear;
    DM.Query1.SQL.Add('select first('+Registros.ToString+') skip('+Skip.ToString+') '+Campos+' from LOCAIS where 1=1 '+Where+' order by LCA_DESCRICAO');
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
  LCA_CODIGO: Integer;
begin
  try
    LCA_CODIGO:=SoNumeros(Req.ContentFields.Field('LCA_CODIGO').AsString);

    FormMain.Logar(PrefixLog+'(visualizar) '+LCA_CODIGO.ToString);

    DM.TBLocais.Close;
    DM.TBLocais.ParamByName('codigo').AsInteger:=LCA_CODIGO;
    DM.TBLocais.Open;
    if DM.TBLocais.IsEmpty then
    raise Exception.Create('Registro não encontrado.');

    Registro:=DM.TBLocais.ToJSONObject;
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
  LCA_CODIGO: Integer;
  LCA_CONVENIADO, LCA_DESCRICAO: String;
begin
  Usuario:=nil;
  try
    LCA_CODIGO:=SoNumeros(Req.ContentFields.Field('LCA_CODIGO').AsString);
    LCA_CONVENIADO:=San(Req.ContentFields.Field('LCA_CONVENIADO').AsString);
    LCA_DESCRICAO:=San(Req.ContentFields.Field('LCA_DESCRICAO').AsString);

    Obrigatorio(LCA_CONVENIADO,'Conveniado');
    Obrigatorio(LCA_DESCRICAO,'Descrição');

    Usuario:=GetUserFromToken(Req);

    FormMain.Logar(PrefixLog+'(atualizar) '+LCA_CODIGO.ToString);

    DM.TBLocais.Close;
    DM.TBLocais.ParamByName('codigo').AsInteger:=LCA_CODIGO;
    DM.TBLocais.Open;
    if DM.TBLocais.IsEmpty then
    raise Exception.Create('Registro não encontrado.');

    DM.TBLocais.Edit;
    DM.TBLocaisLCA_CONVENIADO.Value:=LCA_CONVENIADO;
    DM.TBLocaisLCA_DESCRICAO.Value:=LCA_DESCRICAO;
    DM.TBLocaisLCA_DTATUALIZACAO.Value:=Date;
    DM.TBLocaisLCA_HRATUALIZACAO.Value:=Time;
    DM.TBLocaisLCA_USUARIO.Value:=Usuario.GetValue<String>('USU_APELIDO');
    DM.TBLocais.Post;

    Registro:=DM.TBLocais.ToJSONObject;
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
  LCA_CONVENIADO, LCA_DESCRICAO: String;
begin
  Usuario:=nil;
  try
    LCA_DESCRICAO:=San(Req.ContentFields.Field('LCA_DESCRICAO').AsString);
    LCA_CONVENIADO:=San(Req.ContentFields.Field('LCA_CONVENIADO').AsString);
    LCA_DESCRICAO:=San(Req.ContentFields.Field('LCA_DESCRICAO').AsString);

    Obrigatorio(LCA_CONVENIADO,'Conveniado');
    Obrigatorio(LCA_DESCRICAO,'Descrição');

    Usuario:=GetUserFromToken(Req);

    FormMain.Logar(PrefixLog+'(inserir) ');

    DM.TBLocais.Open;
    DM.TBLocais.Insert;
    DM.TBLocaisLCA_CONVENIADO.Value:=LCA_CONVENIADO;
    DM.TBLocaisLCA_DESCRICAO.Value:=LCA_DESCRICAO;
    DM.TBLocaisLCA_DTATUALIZACAO.Value:=Date;
    DM.TBLocaisLCA_DTCADASTRO.Value:=Date;
    DM.TBLocaisLCA_HRATUALIZACAO.Value:=Time;
    DM.TBLocaisLCA_HRCADASTRO.Value:=Time;
    DM.TBLocaisLCA_USUARIO.Value:=Usuario.GetValue<String>('USU_APELIDO');
    DM.TBLocais.Post;

    Retorno:=TJSONObject.Create;
    Retorno.AddPair('erro','N');
    Retorno.AddPair('msg',DM.TBLocais.ToJSONObject);

    DM.TBLocais.Close;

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
  LCA_CODIGO: Integer;
  Retorno: TJSONObject;
begin
  try
    LCA_CODIGO:=SoNumeros(Req.ContentFields.Field('LCA_CODIGO').AsString);
    if LCA_CODIGO=0 then
    raise Exception.Create('Código não informado');

    FormMain.Logar(PrefixLog+'(excluir) '+LCA_CODIGO.ToString);

    DM.TBLocais.Close;
    DM.TBLocais.ParamByName('codigo').AsInteger:=LCA_CODIGO;
    DM.TBLocais.Open;
    if DM.TBLocais.IsEmpty then
    raise Exception.Create('Registro não encontrado.');

    DM.TBLocais.Delete;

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
  LCA_CODIGO: Integer;
  Retorno: TJSONObject;
begin
  try
    LCA_CODIGO:=Req.ContentFields.Field('LCA_CODIGO').AsInteger;
    if LCA_CODIGO.ToString='0' then
    raise Exception.Create('Código não informado');

    FormMain.Logar(PrefixLog+'(localizar) '+LCA_CODIGO.ToString);

    DM.Query1.Close;
    DM.Query1.SQL.Clear;
    DM.Query1.SQL.Add('select LCA_CODIGO, LCA_DESCRICAO from LOCAIS where LCA_CODIGO=:codigo');
    DM.Query1.ParamByName('codigo').AsInteger:=LCA_CODIGO;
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
  FormLocaisFast: TFormLocaisFast;
begin
  Result:=nil;
  Retorno:=nil;
  Usuario:=nil;
  FormLocaisFast:=nil;
  try
    FormMain.Logar(PrefixLog+'(relatorio)');

    Usuario:=GetUserFromToken(Req);

    DM.TBEmpresa.Close;
    DM.TBEmpresa.ParamByName('codigo').AsInteger:=1;
    DM.TBEmpresa.Open;

    FormLocaisFast:=TFormLocaisFast.Create(nil);
    try
      //conexao da requisicao (a do .dfm aponta para o DM de projeto, que pode ser de outra empresa).
      FormLocaisFast.TR01.Connection:=DM.FDConnection1;
      FormLocaisFast.QY01.Connection:=DM.FDConnection1;
      FormLocaisFast.QY01.Close;
      FormLocaisFast.QY01.Open;
      FormLocaisFast.frxReport1.Variables['TITULO'] :=QuotedStr('Locais');
      CarregarLogoSVGFast(DM,FormLocaisFast.frxReport1);
      FormLocaisFast.frxReport1.Variables['USUARIO']:=QuotedStr(Usuario.GetValue<String>('USU_APELIDO'));
      FormLocaisFast.frxReport1.Variables['HEADER1']:=QuotedStr(DM.TBEmpresaEMP_NOME.Value);
      FormLocaisFast.frxReport1.Variables['HEADER2']:=QuotedStr(DM.TBEmpresaEMP_FONE1.Value+' - '+DM.TBEmpresaEMP_EMAIL.Value);
      FormLocaisFast.frxReport1.Variables['HEADER3']:=QuotedStr(DM.TBEmpresaEMP_CNPJ.Value);

      Retorno:=TJSONObject.Create;
      Retorno.AddPair('erro','N');
      Retorno.AddPair('msg',ExportarRelatorioBase64(FormLocaisFast.frxReport1,FormLocaisFast.frxPDFExport1));
      Result:=Retorno;
    finally
      FreeAndNil(FormLocaisFast);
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