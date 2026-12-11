//Atualizacoes:
//2026.12.08 - Criada: codigos do produto nos fornecedores (port do FormProdutosCodigos do Firenet), ops de firenet/produtos.
unit ProdutosCodigos;

//##############################################################################
// Codigos do produto nos fornecedores (tabela PRODUTOSCODIGOS), port do       //
// FormProdutosCodigos do Firenet. Grava pela TBProdutosCodigos (sem eventos;  //
// o AfterInsert/BeforePost do DataMod do Firenet estao aqui: produto,         //
// auditoria). A tabela tem UNIQUE(PCO_PRODUTO,PCO_FORNECEDOR) e               //
// UNIQUE(PCO_FORNECEDOR,PCO_CODIGOFORNECEDOR): as duas sao conferidas antes   //
// de gravar, com mensagem clara (no Firenet o erro vinha do banco).           //
// O codigo no fornecedor nao passa pelo San (tiraria caracteres comuns em     //
// codigos): vai por parametro, so com Trim. E o mesmo que a importacao do XML //
// da venda procura (VendasImportarXML).                                       //
// Ops: codigos (livre), inserircodigo, atualizarcodigo e excluircodigo        //
// (registradas no Firenet.Produtos). Todas devolvem a lista atualizada.       //
//##############################################################################

interface

uses System.SysUtils, System.JSON, Horse, DataModFirenet;

function Codigos(DM: TDMFirenet; Req: THorseRequest): TJSONObject;
function InserirCodigo(DM: TDMFirenet; Req: THorseRequest): TJSONObject;
function AtualizarCodigo(DM: TDMFirenet; Req: THorseRequest): TJSONObject;
function ExcluirCodigo(DM: TDMFirenet; Req: THorseRequest): TJSONObject;

implementation
uses DataSet.Serialize, Main, Funcoes;

const
  PrefixLog='PRODUTOS.CODIGOS: ';

function RetornoErro(const Msg: String): TJSONObject;
begin
  Result:=TJSONObject.Create;
  Result.AddPair('erro','S');
  Result.AddPair('token','valido');
  Result.AddPair('msg',Msg);
end;

function ApelidoUsuario(Req: THorseRequest): String;
var Usuario: TJSONObject;
begin
  Result:='';
  Usuario:=GetUserFromToken(Req);
  try
    if Assigned(Usuario) then Result:=Usuario.GetValue<String>('USU_APELIDO','');
  finally
    Usuario.Free;
  end;
end;

procedure AbrirCodigos(DM: TDMFirenet; Produto: Integer);
begin
  DM.TBProdutosCodigos.Close;
  DM.TBProdutosCodigos.ParamByName('PRO_CODIGO').AsInteger:=Produto;
  DM.TBProdutosCodigos.Open;
end;

function ListaCodigos(DM: TDMFirenet; Produto: Integer): TJSONObject;
begin
  AbrirCodigos(DM,Produto);
  Result:=TJSONObject.Create;
  Result.AddPair('erro','N');
  Result.AddPair('msg',DM.TBProdutosCodigos.ToJSONArray);
  DM.TBProdutosCodigos.Close;
end;

procedure ConferirProduto(DM: TDMFirenet; Produto: Integer);
begin
  if Produto=0 then raise Exception.Create('Produto não informado.');
  DM.Query1.Close;
  DM.Query1.SQL.Text:='select PRO_CODIGO from PRODUTOS where PRO_CODIGO=:produto';
  DM.Query1.ParamByName('produto').AsInteger:=Produto;
  DM.Query1.Open;
  if DM.Query1.IsEmpty then raise Exception.Create('Produto não encontrado.');
  DM.Query1.Close;
end;

procedure ConferirCodigo(DM: TDMFirenet; Codigo, Produto, Fornecedor: Integer; const CodigoFornecedor: String);
//fornecedor existe e as duas chaves unicas da tabela (Codigo = PCO_CODIGO do proprio registro na edicao; 0 na inclusao).
begin
  if Fornecedor=0 then raise Exception.Create('Informe o fornecedor.');
  if CodigoFornecedor='' then raise Exception.Create('Informe o código do produto no fornecedor.');

  DM.Query1.Close;
  DM.Query1.SQL.Text:='select FOR_CODIGO from FORNECEDORES where FOR_CODIGO=:fornecedor';
  DM.Query1.ParamByName('fornecedor').AsInteger:=Fornecedor;
  DM.Query1.Open;
  if DM.Query1.IsEmpty then raise Exception.Create('Fornecedor '+Fornecedor.ToString+' não encontrado.');
  DM.Query1.Close;

  //UNIQUE(PCO_PRODUTO,PCO_FORNECEDOR): um codigo por fornecedor em cada produto.
  DM.Query1.SQL.Text:='select first 1 PCO_CODIGOFORNECEDOR from PRODUTOSCODIGOS '+
                      'where PCO_PRODUTO=:produto and PCO_FORNECEDOR=:fornecedor and PCO_CODIGO<>:codigo';
  DM.Query1.ParamByName('produto').AsInteger:=Produto;
  DM.Query1.ParamByName('fornecedor').AsInteger:=Fornecedor;
  DM.Query1.ParamByName('codigo').AsInteger:=Codigo;
  DM.Query1.Open;
  if not DM.Query1.IsEmpty then
  raise Exception.Create('Este produto já tem o código '+DM.Query1.FieldByName('PCO_CODIGOFORNECEDOR').AsString+' neste fornecedor. Altere o que já existe.');
  DM.Query1.Close;

  //UNIQUE(PCO_FORNECEDOR,PCO_CODIGOFORNECEDOR): o codigo do fornecedor so aponta para um produto.
  DM.Query1.SQL.Text:='select first 1 PCO_PRODUTO, PRO_NOME from PRODUTOSCODIGOS left join PRODUTOS on PCO_PRODUTO=PRO_CODIGO '+
                      'where PCO_FORNECEDOR=:fornecedor and PCO_CODIGOFORNECEDOR=:codigofornecedor and PCO_CODIGO<>:codigo';
  DM.Query1.ParamByName('fornecedor').AsInteger:=Fornecedor;
  DM.Query1.ParamByName('codigofornecedor').AsString:=CodigoFornecedor;
  DM.Query1.ParamByName('codigo').AsInteger:=Codigo;
  DM.Query1.Open;
  if not DM.Query1.IsEmpty then
  raise Exception.Create('O código '+CodigoFornecedor+' deste fornecedor já está no produto '+
    DM.Query1.FieldByName('PCO_PRODUTO').AsString+' - '+DM.Query1.FieldByName('PRO_NOME').AsString+'.');
  DM.Query1.Close;
end;

function LerCodigoFornecedor(Req: THorseRequest; DM: TDMFirenet): String;
begin
  Result:=Trim(Req.ContentFields.Field('PCO_CODIGOFORNECEDOR').AsString);
  if Length(Result)>DM.TBProdutosCodigosPCO_CODIGOFORNECEDOR.Size then
  raise Exception.Create('O código no fornecedor pode ter até '+DM.TBProdutosCodigosPCO_CODIGOFORNECEDOR.Size.ToString+' caracteres.');
end;

function Codigos(DM: TDMFirenet; Req: THorseRequest): TJSONObject;
//op codigos: PRO_CODIGO.
var PRO_CODIGO: Integer;
begin
  try
    PRO_CODIGO:=SoNumeros(Req.ContentFields.Field('PRO_CODIGO').AsString);
    if PRO_CODIGO=0 then raise Exception.Create('Produto não informado.');
    Result:=ListaCodigos(DM,PRO_CODIGO);
  except on ex:Exception do
    begin
      FormMain.Logar(PrefixLog+'(codigos) exception: '+ex.Message);
      Result:=RetornoErro(ex.Message);
    end;
  end;
end;

function InserirCodigo(DM: TDMFirenet; Req: THorseRequest): TJSONObject;
//op inserircodigo: PRO_CODIGO, PCO_FORNECEDOR e PCO_CODIGOFORNECEDOR.
var
  PRO_CODIGO, PCO_FORNECEDOR: Integer;
  PCO_CODIGOFORNECEDOR, Apelido: String;
begin
  try
    PRO_CODIGO:=SoNumeros(Req.ContentFields.Field('PRO_CODIGO').AsString);
    PCO_FORNECEDOR:=SoNumeros(Req.ContentFields.Field('PCO_FORNECEDOR').AsString);
    PCO_CODIGOFORNECEDOR:=LerCodigoFornecedor(Req,DM);
    ConferirProduto(DM,PRO_CODIGO);
    ConferirCodigo(DM,0,PRO_CODIGO,PCO_FORNECEDOR,PCO_CODIGOFORNECEDOR);

    Apelido:=ApelidoUsuario(Req);
    FormMain.Logar(PrefixLog+'(inserircodigo) produto '+PRO_CODIGO.ToString+', fornecedor '+PCO_FORNECEDOR.ToString+': '+PCO_CODIGOFORNECEDOR);

    AbrirCodigos(DM,PRO_CODIGO);
    DM.TBProdutosCodigos.Insert;
    try
      //AfterInsert e BeforePost da TBProdutosCodigos do Firenet.
      DM.TBProdutosCodigosPCO_PRODUTO.Value:=PRO_CODIGO;
      DM.TBProdutosCodigosPCO_DTCADASTRO.Value:=Date;
      DM.TBProdutosCodigosPCO_HRCADASTRO.Value:=Time;
      DM.TBProdutosCodigosPCO_DTATUALIZACAO.Value:=Date;
      DM.TBProdutosCodigosPCO_HRATUALIZACAO.Value:=Time;
      DM.TBProdutosCodigosPCO_USUARIO.Value:=Apelido;
      DM.TBProdutosCodigosPCO_FORNECEDOR.Value:=PCO_FORNECEDOR;
      DM.TBProdutosCodigosPCO_CODIGOFORNECEDOR.Value:=PCO_CODIGOFORNECEDOR;
      DM.TBProdutosCodigos.Post;
    except
      DM.TBProdutosCodigos.Cancel;
      raise;
    end;

    Result:=ListaCodigos(DM,PRO_CODIGO);
  except on ex:Exception do
    begin
      FormMain.Logar(PrefixLog+'(inserircodigo) exception: '+ex.Message);
      Result:=RetornoErro(ex.Message);
    end;
  end;
end;

function AtualizarCodigo(DM: TDMFirenet; Req: THorseRequest): TJSONObject;
//op atualizarcodigo: PRO_CODIGO, PCO_CODIGO, PCO_FORNECEDOR e PCO_CODIGOFORNECEDOR.
var
  PRO_CODIGO, PCO_CODIGO, PCO_FORNECEDOR: Integer;
  PCO_CODIGOFORNECEDOR: String;
begin
  try
    PRO_CODIGO:=SoNumeros(Req.ContentFields.Field('PRO_CODIGO').AsString);
    PCO_CODIGO:=SoNumeros(Req.ContentFields.Field('PCO_CODIGO').AsString);
    PCO_FORNECEDOR:=SoNumeros(Req.ContentFields.Field('PCO_FORNECEDOR').AsString);
    PCO_CODIGOFORNECEDOR:=LerCodigoFornecedor(Req,DM);
    ConferirProduto(DM,PRO_CODIGO);
    ConferirCodigo(DM,PCO_CODIGO,PRO_CODIGO,PCO_FORNECEDOR,PCO_CODIGOFORNECEDOR);

    AbrirCodigos(DM,PRO_CODIGO);
    if not DM.TBProdutosCodigos.Locate('PCO_CODIGO',PCO_CODIGO,[]) then
    raise Exception.Create('Código não encontrado neste produto.');
    FormMain.Logar(PrefixLog+'(atualizarcodigo) '+PCO_CODIGO.ToString+', fornecedor '+PCO_FORNECEDOR.ToString+': '+PCO_CODIGOFORNECEDOR);

    DM.TBProdutosCodigos.Edit;
    try
      //BeforePost da TBProdutosCodigos do Firenet.
      DM.TBProdutosCodigosPCO_DTATUALIZACAO.Value:=Date;
      DM.TBProdutosCodigosPCO_HRATUALIZACAO.Value:=Time;
      DM.TBProdutosCodigosPCO_USUARIO.Value:=ApelidoUsuario(Req);
      DM.TBProdutosCodigosPCO_FORNECEDOR.Value:=PCO_FORNECEDOR;
      DM.TBProdutosCodigosPCO_CODIGOFORNECEDOR.Value:=PCO_CODIGOFORNECEDOR;
      DM.TBProdutosCodigos.Post;
    except
      DM.TBProdutosCodigos.Cancel;
      raise;
    end;

    Result:=ListaCodigos(DM,PRO_CODIGO);
  except on ex:Exception do
    begin
      FormMain.Logar(PrefixLog+'(atualizarcodigo) exception: '+ex.Message);
      Result:=RetornoErro(ex.Message);
    end;
  end;
end;

function ExcluirCodigo(DM: TDMFirenet; Req: THorseRequest): TJSONObject;
//op excluircodigo: PRO_CODIGO e PCO_CODIGO.
var PRO_CODIGO, PCO_CODIGO: Integer;
begin
  try
    PRO_CODIGO:=SoNumeros(Req.ContentFields.Field('PRO_CODIGO').AsString);
    PCO_CODIGO:=SoNumeros(Req.ContentFields.Field('PCO_CODIGO').AsString);
    AbrirCodigos(DM,PRO_CODIGO);
    if not DM.TBProdutosCodigos.Locate('PCO_CODIGO',PCO_CODIGO,[]) then
    raise Exception.Create('Código não encontrado neste produto.');
    FormMain.Logar(PrefixLog+'(excluircodigo) '+PCO_CODIGO.ToString+' do produto '+PRO_CODIGO.ToString);
    DM.TBProdutosCodigos.Delete;

    Result:=ListaCodigos(DM,PRO_CODIGO);
  except on ex:Exception do
    begin
      FormMain.Logar(PrefixLog+'(excluircodigo) exception: '+ex.Message);
      Result:=RetornoErro(ex.Message);
    end;
  end;
end;

end.
