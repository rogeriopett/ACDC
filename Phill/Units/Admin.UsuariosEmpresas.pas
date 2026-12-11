//Atualizacoes:
//2026.12.02 - Vendedor do usuario na empresa (USE_VENDEDOR): gravado no inserir, op atualizar (login no Firenet e vendedor),
//             op vendedores (localizador com os vendedores da base da empresa) e VEN_NOME na listagem. As ops novas sao so do admin.
unit Admin.UsuariosEmpresas;

interface

uses Horse, System.JSON, System.SysUtils, DataSet.Serialize, Main, DataModAngus, System.Hash;

procedure RegistrarRotas;
procedure VerificarOperacao(Req: THorseRequest; Res: THorseResponse; Next: TProc);

function Listar(DM: TDMAngus; Req: THorseRequest): TJSONObject;
function Inserir(DM: TDMAngus; Req: THorseRequest): TJSONObject;
function Excluir(DM: TDMAngus; Req: THorseRequest): TJSONObject;
function Acesso(DM: TDMAngus; Req: THorseRequest): TJSONObject;
function Atualizar(DM: TDMAngus; Req: THorseRequest): TJSONObject;
function Vendedores(DM: TDMAngus; Req: THorseRequest): TJSONObject;

//usadas tambem pelo Admin.EmpresasUsuarios.
procedure SetarVendedorUsuemp(DM: TDMAngus; USE_EMPRESA, USE_VENDEDOR: Integer);
procedure PreencherVendedores(DM: TDMAngus; Lista: TJSONArray);

const
  PrefixLog='ADMIN.USUARIOSEMPRESAS: ';
  Campos='USE_ACESSO, USE_EMPRESA, USE_FIRENET, USE_USUARIO, USE_VENDEDOR, EMP_FONE1, EMP_NOME, EMP_STATUS, USU_NOME';

implementation
uses Funcoes, Acessos, DataModFirenet, System.Generics.Collections;

procedure RegistrarRotas;
begin
  THorse.AddCallback(FormMain.Privado()).Post('/admin/usuariosempresas', VerificarOperacao);
  //THorse.Post('/admin/usuarios', VerificarOperacao);
  FormMain.Logar(PrefixLog+'Registrou rotas.');
end;

procedure VerificarOperacao(Req: THorseRequest; Res: THorseResponse; Next: TProc);
var
  DM: TDMAngus;
  Retorno: TJSONObject;
  Operacao: String;
begin
  try
    DM:=TDMAngus.Create(nil);

    Operacao:=Req.ContentFields.Field('op').AsString;

    if Operacao='listar'  then Res.Send( Listar(DM,Req)  ).Status(200) else
    if Operacao='inserir' then Res.Send( Inserir(DM,Req) ).Status(200) else
    if Operacao='excluir' then Res.Send( Excluir(DM,Req) ).Status(200) else
    if Operacao='acesso'  then Res.Send( Acesso(DM,Req)  ).Status(200) else
    if Operacao='atualizar'  then Res.Send( Atualizar(DM,Req)  ).Status(200) else
    if Operacao='vendedores' then Res.Send( Vendedores(DM,Req) ).Status(200) else
    begin
      FormMain.Logar(PrefixLog+'sem op.');
      Retorno:=TJSONObject.Create;
      Retorno.AddPair('erro','S');
      Retorno.AddPair('token','valido');
      Retorno.AddPair('msg','Recurso não encontrado.');
      Res.Send<TJSONObject>(Retorno).Status(404);
    end;

  finally
     FreeAndNil(DM);
  end;
end;

function Listar(DM: TDMAngus; Req: THorseRequest): TJSONObject;
var
  Retorno: TJSONObject;
  Lista: TJSONArray;
  USE_USUARIO: Integer;
begin
  try
    USE_USUARIO:=Req.ContentFields.Field('USE_USUARIO').AsInteger;
    if USE_USUARIO=0 then
    raise Exception.Create('Empresa não informada.');

    FormMain.Logar(PrefixLog+'(listar) Usuario: '+USE_USUARIO.ToString);

    DM.Query1.Close;
    DM.Query1.SQL.Clear;
    DM.Query1.SQL.Add(
      'select '+Campos+' from USUEMP '+
      'left join EMPRESAS on USE_EMPRESA=EMP_CODIGO '+
      'left join USUARIOS on USE_USUARIO=USU_CODIGO '+
      'where USE_USUARIO=:usuario order by EMP_NOME');
    DM.Query1.ParamByName('usuario').AsInteger:=USE_USUARIO;
    DM.Query1.Open;

    Lista:=DM.Query1.ToJSONArray;
    DM.Query1.Close;
    PreencherVendedores(DM,Lista);

    Retorno:=TJSONObject.Create;
    Retorno.AddPair('erro','N');
    Retorno.AddPair('msg',Lista);
    Result:=Retorno;
  except on ex:exception do
    begin
      FormMain.Logar(PrefixLog+'(listar) exception: '+ex.Message);
      Retorno:=TJSONObject.Create;
      Retorno.AddPair('erro','S');
      Retorno.AddPair('token','valido');
      Retorno.AddPair('msg',ex.Message);
      Result:=Retorno;
    end;
  end;
end;

function Inserir(DM: TDMAngus; Req: THorseRequest): TJSONObject;
var
  Retorno: TJSONObject;
  USE_EMPRESA, USE_USUARIO: Integer;
begin
  try
    USE_EMPRESA:=Req.ContentFields.Field('USE_EMPRESA').AsInteger;
    USE_USUARIO:=Req.ContentFields.Field('USE_USUARIO').AsInteger;

    Obrigatorio(USE_EMPRESA.ToString,'Empresa','0');
    Obrigatorio(USE_USUARIO.ToString,'Usuário','0');

    FormMain.Logar(PrefixLog+'(inserir) '+USE_EMPRESA.ToString+' - '+USE_USUARIO.ToString);

    DM.TBUsuemp.Open;
    DM.TBUsuemp.Insert;
    DM.TBUsuempUSE_ACESSO.Value:='S';
    DM.TBUsuempUSE_EMPRESA.Value:=USE_EMPRESA;
    DM.TBUsuempUSE_FIRENET.Value:=San(Req.ContentFields.Field('USE_FIRENET').AsString);
    SetarVendedorUsuemp(DM,USE_EMPRESA,SoNumeros(Req.ContentFields.Field('USE_VENDEDOR').AsString));
    DM.TBUsuempUSE_USUARIO.Value:=USE_USUARIO;
    DM.TBUsuemp.Post;

    Retorno:=TJSONObject.Create;
    Retorno.AddPair('erro','N');
    Retorno.AddPair('msg',DM.TBUsuemp.ToJSONObject);

    DM.TBUsuemp.Close;
    Result:=Retorno;
  except on ex:exception do
    begin
      FormMain.Logar(PrefixLog+'(inserir) exception: '+ex.Message);
      Retorno:=TJSONObject.Create;
      Retorno.AddPair('erro','S');
      Retorno.AddPair('token','valido');
      Retorno.AddPair('msg',ex.Message);
      Result:=Retorno;
    end;
  end;
end;

function Excluir(DM: TDMAngus; Req: THorseRequest): TJSONObject;
var
  USE_EMPRESA, USE_USUARIO: Integer;
  Retorno: TJSONObject;
begin
  try
    USE_EMPRESA:=Req.ContentFields.Field('USE_EMPRESA').AsInteger;
    USE_USUARIO:=Req.ContentFields.Field('USE_USUARIO').AsInteger;

    Obrigatorio(USE_EMPRESA.ToString,'Empresa','0');
    Obrigatorio(USE_USUARIO.ToString,'Usuário','0');

    FormMain.Logar(PrefixLog+'(excluir) '+USE_EMPRESA.ToString+' - '+USE_USUARIO.ToString);

    DM.TBUsuemp.Close;
    DM.TBUsuemp.ParamByName('empresa').AsInteger:=USE_EMPRESA;
    DM.TBUsuemp.ParamByName('usuario').AsInteger:=USE_USUARIO;
    DM.TBUsuemp.Open;
    if DM.TBUsuemp.IsEmpty then
    raise Exception.Create('Registro não encontrado.');

    DM.TBUsuemp.Delete;
    DM.TBUsuemp.Close;

    Retorno:=TJSONObject.Create;
    Retorno.AddPair('erro','N');
    Retorno.AddPair('msg','Usuário eliminado com sucesso.');

    Result:=Retorno;
  except on ex:exception do
    begin
      FormMain.Logar(PrefixLog+'(excluir) exception: '+ex.Message);
      Retorno:=TJSONObject.Create;
      Retorno.AddPair('erro','S');
      Retorno.AddPair('token','valido');
      Retorno.AddPair('msg',ex.Message);
      Result:=Retorno;
    end;
  end;
end;

function Acesso(DM: TDMAngus; Req: THorseRequest): TJSONObject;
var
  Retorno: TJSONObject;
  USE_EMPRESA, USE_USUARIO: Integer;
  USE_ACESSO: String;
begin
  try
    USE_EMPRESA:=Req.ContentFields.Field('USE_EMPRESA').AsInteger;
    USE_USUARIO:=Req.ContentFields.Field('USE_USUARIO').AsInteger;
    USE_ACESSO:=San(Req.ContentFields.Field('USE_ACESSO').AsString);

    Obrigatorio(USE_EMPRESA.ToString,'Empresa','0');
    Obrigatorio(USE_USUARIO.ToString,'Usuário','0');

    FormMain.Logar(PrefixLog+'(acesso) '+USE_EMPRESA.ToString+' - '+USE_USUARIO.ToString+' - '+USE_ACESSO);

    DM.Query1.Close;
    DM.Query1.SQL.Clear;
    DM.Query1.SQL.Add('update USUEMP set USE_ACESSO=:acesso where USE_EMPRESA=:empresa and USE_USUARIO=:usuario');
    DM.Query1.ParamByName('acesso').AsString:=USE_ACESSO;
    DM.Query1.ParamByName('empresa').AsInteger:=USE_EMPRESA;
    DM.Query1.ParamByName('usuario').AsInteger:=USE_USUARIO;
    DM.Query1.ExecSQL;

    Retorno:=TJSONObject.Create;
    Retorno.AddPair('erro','N');
    Retorno.AddPair('msg','Acesso alterado com sucesso.');
    Result:=Retorno;

  except on ex:exception do
    begin
      FormMain.Logar(PrefixLog+'(acesso) exception: '+ex.Message);
      Retorno:=TJSONObject.Create;
      Retorno.AddPair('erro','S');
      Retorno.AddPair('token','valido');
      Retorno.AddPair('msg',ex.Message);
      Result:=Retorno;
    end;
  end;
end;

//###### VENDEDOR DO USUARIO NA EMPRESA (USE_VENDEDOR) #######

function InteiroJSON(Item: TJSONObject; const Nome: String): Integer;
//valor inteiro de um campo do JSON da listagem (nulo ou ausente = 0).
var Valor: TJSONValue;
begin
  Valor:=Item.GetValue(Nome);
  if (Valor=nil) or (Valor is TJSONNull) then Result:=0 else Result:=StrToIntDef(Valor.Value,0);
end;

function BaseEmpresa(DM: TDMAngus; USE_EMPRESA: Integer): TDMFirenet;
//conecta na base da empresa (pelo EMP_HASH), onde fica o cadastro dos vendedores. Quem chama libera.
var Hash: String;
begin
  DM.Query1.Close;
  DM.Query1.SQL.Text:='select EMP_HASH from EMPRESAS where EMP_CODIGO=:codigo';
  DM.Query1.ParamByName('codigo').AsInteger:=USE_EMPRESA;
  DM.Query1.Open;
  Hash:=DM.Query1.FieldByName('EMP_HASH').AsString;
  DM.Query1.Close;
  if Hash='' then
  raise Exception.Create('Empresa não encontrada.');

  Result:=TDMFirenet.Create(nil);
  try
    Result.SetarBancoEmpresa(Hash);
  except
    Result.Free;
    raise;
  end;
end;

procedure SetarVendedorUsuemp(DM: TDMAngus; USE_EMPRESA, USE_VENDEDOR: Integer);
//USE_VENDEDOR da TBUsuemp (em insert ou edit). 0 = o usuario nao e vendedor na empresa.
//O vendedor fica na base da empresa (sem FK): confere se existe e esta ativo. Mais de um usuario pode ter o mesmo vendedor.
var DMF: TDMFirenet;
begin
  if USE_VENDEDOR<=0 then
  begin
    DM.TBUsuempUSE_VENDEDOR.Clear;
    Exit;
  end;

  DMF:=BaseEmpresa(DM,USE_EMPRESA);
  try
    DMF.Query1.Close;
    DMF.Query1.SQL.Text:='select VEN_STATUS from VENDEDORES where VEN_CODIGO=:codigo';
    DMF.Query1.ParamByName('codigo').AsInteger:=USE_VENDEDOR;
    DMF.Query1.Open;
    if DMF.Query1.IsEmpty then
    raise Exception.Create('Vendedor '+USE_VENDEDOR.ToString+' não encontrado na empresa.');
    if DMF.Query1.FieldByName('VEN_STATUS').AsString='I' then
    raise Exception.Create('O vendedor '+USE_VENDEDOR.ToString+' está inativo.');
    DMF.Query1.Close;
  finally
    FreeAndNil(DMF);
  end;
  DM.TBUsuempUSE_VENDEDOR.Value:=USE_VENDEDOR;
end;

procedure PreencherVendedores(DM: TDMAngus; Lista: TJSONArray);
//acrescenta VEN_NOME (nome do USE_VENDEDOR na base da empresa) em cada registro da listagem, com uma conexao por empresa.
//Base indisponivel ou vendedor excluido nao impedem a listagem: o nome vem com o aviso entre parenteses.
var
  i, Empresa, Vendedor: Integer;
  Item: TJSONObject;
  Bases: TObjectDictionary<Integer,TDMFirenet>;
  DMF: TDMFirenet;
  Nome: String;
begin
  Bases:=TObjectDictionary<Integer,TDMFirenet>.Create([doOwnsValues]);
  try
    for i:=0 to Lista.Count-1 do
    begin
      if not (Lista.Items[i] is TJSONObject) then
      Continue;
      Item:=TJSONObject(Lista.Items[i]);
      Empresa:=InteiroJSON(Item,'USE_EMPRESA');
      Vendedor:=InteiroJSON(Item,'USE_VENDEDOR');
      Nome:='';
      if Vendedor>0 then
      begin
        if not Bases.TryGetValue(Empresa,DMF) then
        begin
          try
            DMF:=BaseEmpresa(DM,Empresa);
          except
            DMF:=nil; //nao tenta de novo nas proximas linhas da mesma empresa.
          end;
          Bases.Add(Empresa,DMF);
        end;

        if DMF=nil then
        Nome:='(base da empresa indisponível)' else
        try
          DMF.Query1.Close;
          DMF.Query1.SQL.Text:='select VEN_NOME, VEN_STATUS from VENDEDORES where VEN_CODIGO=:codigo';
          DMF.Query1.ParamByName('codigo').AsInteger:=Vendedor;
          DMF.Query1.Open;
          if DMF.Query1.IsEmpty then
          Nome:='(vendedor não encontrado)' else
          begin
            Nome:=DMF.Query1.FieldByName('VEN_NOME').AsString;
            if DMF.Query1.FieldByName('VEN_STATUS').AsString='I' then Nome:=Nome+' (inativo)';
          end;
          DMF.Query1.Close;
        except on ex:Exception do
          Nome:='(erro: '+ex.Message+')';
        end;
      end;
      Item.AddPair('VEN_NOME',Nome);
    end;
  finally
    FreeAndNil(Bases);
  end;
end;

function Atualizar(DM: TDMAngus; Req: THorseRequest): TJSONObject;
//edita a associacao usuario x empresa: USE_FIRENET (login no Firenet) e USE_VENDEDOR (0 ou vazio = nao e vendedor). So admin.
//Devolve o registro com o VEN_NOME.
var
  Retorno: TJSONObject;
  Lista: TJSONArray;
  USE_EMPRESA, USE_USUARIO, USE_VENDEDOR: Integer;
begin
  try
    ExigirAdmin(Req);

    USE_EMPRESA :=SoNumeros(Req.ContentFields.Field('USE_EMPRESA').AsString);
    USE_USUARIO :=SoNumeros(Req.ContentFields.Field('USE_USUARIO').AsString);
    USE_VENDEDOR:=SoNumeros(Req.ContentFields.Field('USE_VENDEDOR').AsString);

    Obrigatorio(USE_EMPRESA.ToString,'Empresa','0');
    Obrigatorio(USE_USUARIO.ToString,'Usuário','0');

    FormMain.Logar(PrefixLog+'(atualizar) '+USE_EMPRESA.ToString+' - '+USE_USUARIO.ToString+' vendedor '+USE_VENDEDOR.ToString);

    DM.TBUsuemp.Close;
    DM.TBUsuemp.ParamByName('empresa').AsInteger:=USE_EMPRESA;
    DM.TBUsuemp.ParamByName('usuario').AsInteger:=USE_USUARIO;
    DM.TBUsuemp.Open;
    if DM.TBUsuemp.IsEmpty then
    raise Exception.Create('Associação do usuário com a empresa não encontrada.');

    DM.TBUsuemp.Edit;
    DM.TBUsuempUSE_FIRENET.Value:=San(Req.ContentFields.Field('USE_FIRENET').AsString);
    SetarVendedorUsuemp(DM,USE_EMPRESA,USE_VENDEDOR);
    DM.TBUsuemp.Post;

    Lista:=TJSONArray.Create;
    try
      Lista.AddElement(DM.TBUsuemp.ToJSONObject);
      DM.TBUsuemp.Close;
      PreencherVendedores(DM,Lista);
      Retorno:=TJSONObject.Create;
      Retorno.AddPair('erro','N');
      Retorno.AddPair('msg',Lista.Remove(0)); //o registro sai da lista (a resposta passa a ser a dona).
    finally
      Lista.Free;
    end;
    Result:=Retorno;

  except on ex:exception do
    begin
      FormMain.Logar(PrefixLog+'(atualizar) exception: '+ex.Message);
      Retorno:=TJSONObject.Create;
      Retorno.AddPair('erro','S');
      Retorno.AddPair('token','valido');
      Retorno.AddPair('msg',ex.Message);
      Result:=Retorno;
    end;
  end;
end;

function Vendedores(DM: TDMAngus; Req: THorseRequest): TJSONObject;
//vendedores da base da empresa (USE_EMPRESA) para o localizador do admin. pesquisa: o codigo (exato) ou parte do nome.
//Ate 50, por nome, com VEN_STATUS. So admin.
var
  DMF: TDMFirenet;
  Retorno: TJSONObject;
  USE_EMPRESA, Codigo: Integer;
  Pesquisa: String;
begin
  DMF:=nil;
  try
    try
      ExigirAdmin(Req);

      USE_EMPRESA:=SoNumeros(Req.ContentFields.Field('USE_EMPRESA').AsString);
      Obrigatorio(USE_EMPRESA.ToString,'Empresa','0');
      Pesquisa:=UpperCase(Trim(San(Req.ContentFields.Field('pesquisa').AsString)));

      DMF:=BaseEmpresa(DM,USE_EMPRESA);
      DMF.Query1.Close;
      DMF.Query1.SQL.Clear;
      DMF.Query1.SQL.Add('select first 50 VEN_CODIGO, VEN_NOME, VEN_STATUS from VENDEDORES');
      if TryStrToInt(Pesquisa,Codigo) then
      begin
        DMF.Query1.SQL.Add('where VEN_CODIGO=:codigo');
        DMF.Query1.ParamByName('codigo').AsInteger:=Codigo;
      end else
      if Pesquisa<>'' then
      begin
        DMF.Query1.SQL.Add('where upper(VEN_NOME) like :nome');
        DMF.Query1.ParamByName('nome').AsString:='%'+Pesquisa+'%';
      end;
      DMF.Query1.SQL.Add('order by VEN_NOME');
      DMF.Query1.Open;

      Retorno:=TJSONObject.Create;
      Retorno.AddPair('erro','N');
      Retorno.AddPair('msg',DMF.Query1.ToJSONArray);
      DMF.Query1.Close;
      Result:=Retorno;

    except on ex:exception do
      begin
        FormMain.Logar(PrefixLog+'(vendedores) exception: '+ex.Message);
        Retorno:=TJSONObject.Create;
        Retorno.AddPair('erro','S');
        Retorno.AddPair('token','valido');
        Retorno.AddPair('msg',ex.Message);
        Result:=Retorno;
      end;
    end;
  finally
    FreeAndNil(DMF);
  end;
end;

end.
