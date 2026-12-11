//Atualizacoes:
//2026.12.07 - Criada: importar arquivo XML de NF-e no pedido de venda (FormVendasImportarXML do Firenet): le o XML enviado pelo Angus
//             (arquivo do computador do usuario, nada fica no servidor), confere o emitente, cadastra o fornecedor e as unidades que
//             faltam, associa os itens aos produtos locais (PRODUTOSCODIGOS), cadastra os produtos e atualiza o pedido.
//2026.12.07 - Conversoes do IPI, ISSQN e modBC/modBCST pelo pcnConversaoNFe (com o ACBrNFe.Conversao dava tipos incompativeis).
//2026.12.08 - Tipos e funcoes de leitura/cadastro na interface, para a importacao de produtos (ProdutosImportarXML); CadastrarProduto
//             com opcoes (familia, grupo, marca, fornecedor e unidade do XML); a venda usa as opcoes vazias (padroes, como antes).
unit VendasImportarXML;

//##############################################################################
// Ops de firenet/vendas (todas com VED_CODIGO e o arquivo XML no FormData):  //
// - xmlabrir: le o XML e devolve emitente e itens (AbrirXML1Click);          //
// - xmlassociar: SEQUENCIA + PRO_CODIGO, associa o codigo do item no         //
//   fornecedor ao produto local (InformarOProdutoLocal1Click);               //
// - xmlcadastrar: SEQUENCIA (um item) ou TODOS=S, cadastra os produtos que   //
//   faltam (CadastrarProdutoSelecionado1Click/CadastrarTodosOsProdutos1Click);//
// - xmlatualizar: atualiza o pedido conforme o XML                           //
//   (AtualizarPedidoConformeXML1Click) e devolve a venda (Visualizar).       //
// O XML e lido de novo a cada op (o Phill nao guarda estado entre as         //
// requisicoes). Diferencas do Firenet: o emitente e conferido antes de       //
// cadastrar qualquer coisa e, como ele tem de ser o cliente do pedido, o     //
// cliente nao e cadastrado; o CST PIS vazio dava erro (faltava o else).      //
//##############################################################################

interface

uses System.SysUtils, System.JSON, Horse, DataModFirenet, ACBrNFe.Classes;

type
  TVisualizarVenda=function(DM: TDMFirenet; Req: THorseRequest): TJSONObject; //o Visualizar de firenet/vendas.

  TItemXML=record
    Sequencia, Excecao, Cfop, CstIcms, CstIpi, CstPis, CstCofins, CodigoLocal: Integer;
    Codigo, Nome, Unidade, CodigoBarras, ClassFiscal, Cest, Fci, ModIcms, ModIcmsST, Origem, IncentivoIss, IndicadorIss, TipoIss: String;
    AliqCofins, AliqCofinsST, AliqIcms, AliqIcmsAdicST, AliqIcmsRed, AliqIcmsST, AliqIpi, AliqIss, AliqPis, AliqPisST: Double;
    Quantidade, ValorUnit, ValorTotal: Double;
    ProdutoNome: String;
    TemNoPedido: Boolean;
  end;

  TXMLVenda=record
    Nome, CNPJ, IE: String;  //emitente; CNPJ so com os digitos
    Fornecedor: Integer;
    FornecedorNome: String;
    Mensagens: TArray<String>;
    Itens: TArray<TItemXML>;
  end;

  TOpcoesProdutoXML=record //CadastrarProduto: 0/False = padroes dos parametros (importacao no pedido de venda).
    Familia, Grupo, Marca, Fornecedor: Integer;
    UnidadeDoXML: Boolean; //True: PRO_UNIDADE = a do item (FormProdutosImportar); False: PAR_PROUNIDADE.
  end;

function ImportarXML(DM: TDMFirenet; Req: THorseRequest; const Operacao: String; Visualizar: TVisualizarVenda): TJSONObject;
function Digitos(const Texto: String): String;
function TextoDoArquivo(Req: THorseRequest): String;
function LerItem(NFe: TNFe; I: Integer): TItemXML;
function LocalizarFornecedor(DM: TDMFirenet; const CNPJ: String; out Nome: String): Integer;
function ProdutoDoFornecedor(DM: TDMFirenet; Fornecedor: Integer; const Codigo: String): Integer;
procedure CadastrarFornecedor(DM: TDMFirenet; Req: THorseRequest; NFe: TNFe; var X: TXMLVenda);
procedure CadastrarUnidade(DM: TDMFirenet; Req: THorseRequest; const Unidade: String; var X: TXMLVenda);
procedure AssociarCodigo(DM: TDMFirenet; Req: THorseRequest; Fornecedor, Produto: Integer; const Codigo: String);
function CadastrarProduto(DM: TDMFirenet; Req: THorseRequest; const I: TItemXML; const Opcoes: TOpcoesProdutoXML): Integer;

implementation
uses System.Classes, Data.DB, ACBrNFe, ACBrDFe.Conversao, pcnConversaoNFe, Main, Funcoes, Firenet.Produtos;
//os campos de IPI, ISSQN e modBC/modBCST do TNFe sao dos tipos do pcnConversaoNFe (nao do ACBrNFe.Conversao).

const
  PrefixLog='VENDAS.IMPORTARXML: ';
  TamanhoMaximo=5*1024*1024;


function RetornoErro(const Msg: String): TJSONObject;
begin
  Result:=TJSONObject.Create;
  Result.AddPair('erro','S');
  Result.AddPair('token','valido');
  Result.AddPair('msg',Msg);
end;

function ApelidoUsuario(Req: THorseRequest): String;
//o GetUserFromToken cria um objeto novo a cada chamada.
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

function Digitos(const Texto: String): String;
var C: Char;
begin
  Result:='';
  for C in Texto do
    if CharInSet(C,['0'..'9']) then Result:=Result+C;
end;

function TextoDoArquivo(Req: THorseRequest): String;
//o XML enviado pelo Angus (primeiro arquivo do FormData), em UTF-8.
var
  Stream: TStream;
  Dados: TBytes;
begin
  if (Req.RawWebRequest.Files.Count=0) or (Req.RawWebRequest.Files[0].Stream.Size<=0) then
  raise Exception.Create('Selecione o arquivo XML.');
  Stream:=Req.RawWebRequest.Files[0].Stream;
  if Stream.Size>TamanhoMaximo then
  raise Exception.Create('Arquivo muito grande para um XML de NF-e.');
  SetLength(Dados,Stream.Size);
  Stream.Position:=0;
  Stream.ReadBuffer(Dados[0],Stream.Size);
  Result:=TEncoding.UTF8.GetString(Dados);
end;

function Opcao(const Valor: String; const Lista: array of String; const Padrao: String): String;
//a opcao da lista que comeca com '<valor> - '; Padrao se o valor vier vazio ou nao estiver na lista.
var S: String;
begin
  Result:=Padrao;
  if Valor='' then Exit;
  for S in Lista do
    if S.StartsWith(Valor+' - ') then Exit(S);
end;

procedure AbrirVenda(DM: TDMFirenet; VED_CODIGO: Integer);
begin
  DM.TBVendas.Close;
  DM.TBVendas.ParamByName('codigo').AsInteger:=VED_CODIGO;
  DM.TBVendas.Open;
  if DM.TBVendas.IsEmpty then
  raise Exception.Create('Nenhum pedido de venda selecionado.');
  if DM.TBVendasVED_STATUS.Value<>'A' then
  raise Exception.Create('Este pedido de venda não está em aberto.');
end;

function LocalizarFornecedor(DM: TDMFirenet; const CNPJ: String; out Nome: String): Integer;
begin
  DM.Query1.Close;
  DM.Query1.SQL.Text:='select first 1 FOR_CODIGO, FOR_NOME from FORNECEDORES where FOR_CNPJ=:cnpj';
  DM.Query1.ParamByName('cnpj').AsString:=FormatarCPFCNPJ(CNPJ);
  DM.Query1.Open;
  Result:=DM.Query1.FieldByName('FOR_CODIGO').AsInteger;
  Nome:=DM.Query1.FieldByName('FOR_NOME').AsString;
  DM.Query1.Close;
end;

function ProdutoDoFornecedor(DM: TDMFirenet; Fornecedor: Integer; const Codigo: String): Integer;
//o produto local associado ao codigo do item no fornecedor (so quando ha uma associacao, como no Firenet).
begin
  Result:=0;
  DM.Query1.Close;
  DM.Query1.SQL.Text:='select PCO_PRODUTO from PRODUTOSCODIGOS where PCO_FORNECEDOR=:fornecedor and PCO_CODIGOFORNECEDOR=:codigo';
  DM.Query1.ParamByName('fornecedor').AsInteger:=Fornecedor;
  DM.Query1.ParamByName('codigo').AsString:=Codigo;
  DM.Query1.Open;
  DM.Query1.FetchAll;
  if DM.Query1.RecordCount=1 then Result:=DM.Query1.FieldByName('PCO_PRODUTO').AsInteger;
  DM.Query1.Close;
end;

procedure CadastrarFornecedor(DM: TDMFirenet; Req: THorseRequest; NFe: TNFe; var X: TXMLVenda);
//padroes do TBFornecedoresAfterInsert do Firenet e os dados do emitente.
var Apelido: String;
begin
  Apelido:=ApelidoUsuario(Req);
  DM.TBFornecedores.Close;
  DM.TBFornecedores.ParamByName('codigo').AsInteger:=0;
  DM.TBFornecedores.Open;
  DM.TBFornecedores.Insert;
  DM.TBFornecedoresFOR_ATIVIDADE.Value:=DM.TBParametrosPAR_CLI_ATIVIDADE.Value; //mesmo parametro do cliente.
  DM.TBFornecedoresFOR_ESTADOCIVIL.Value:='NAO TEM';
  DM.TBFornecedoresFOR_FONE1.Value:=DM.TBParametrosPAR_DDDPADRAO.Value;
  DM.TBFornecedoresFOR_FONE2.Value:=DM.TBParametrosPAR_DDDPADRAO.Value;
  DM.TBFornecedoresFOR_FONE3.Value:=DM.TBParametrosPAR_DDDPADRAO.Value;
  DM.TBFornecedoresFOR_STATUS.Value:='A';
  DM.TBFornecedoresFOR_TIPOPESSOA.Value:='J';
  DM.TBFornecedoresFOR_BAIRRO.Value:=Copy(NFe.Emit.EnderEmit.xBairro,1,DM.TBFornecedoresFOR_BAIRRO.Size);
  DM.TBFornecedoresFOR_CEP.Value:=FormatarCEP(IntToStr(NFe.Emit.EnderEmit.CEP));
  DM.TBFornecedoresFOR_CIDADE.Value:=Copy(NFe.Emit.EnderEmit.xMun,1,DM.TBFornecedoresFOR_CIDADE.Size);
  DM.TBFornecedoresFOR_CIDADECODIGO.Value:=NFe.Emit.EnderEmit.cMun;
  DM.TBFornecedoresFOR_CNPJ.Value:=FormatarCPFCNPJ(X.CNPJ);
  DM.TBFornecedoresFOR_COMPLEMENTO.Value:=Copy(NFe.Emit.EnderEmit.xCpl,1,DM.TBFornecedoresFOR_COMPLEMENTO.Size);
  DM.TBFornecedoresFOR_ENDERECO.Value:=Copy(NFe.Emit.EnderEmit.xLgr,1,DM.TBFornecedoresFOR_ENDERECO.Size);
  DM.TBFornecedoresFOR_ESTADO.Value:=NFe.Emit.EnderEmit.UF;
  DM.TBFornecedoresFOR_ESTADOCODIGO.Value:=NFe.Emit.EnderEmit.cMun div 100000; //os 2 primeiros digitos do codigo IBGE da cidade.
  DM.TBFornecedoresFOR_IE.Value:=X.IE;
  DM.TBFornecedoresFOR_NOME.Value:=Copy(X.Nome,1,DM.TBFornecedoresFOR_NOME.Size);
  DM.TBFornecedoresFOR_NUMERO.Value:=Copy(NFe.Emit.EnderEmit.nro,1,DM.TBFornecedoresFOR_NUMERO.Size);
  DM.TBFornecedoresFOR_PAIS.Value:=NFe.Emit.EnderEmit.xPais;
  DM.TBFornecedoresFOR_PAISCODIGO.Value:=NFe.Emit.EnderEmit.cPais;
  DM.TBFornecedoresFOR_DTCADASTRO.Value:=Date;
  DM.TBFornecedoresFOR_HRCADASTRO.Value:=Time;
  DM.TBFornecedoresFOR_DTATUALIZACAO.Value:=Date;
  DM.TBFornecedoresFOR_HRATUALIZACAO.Value:=Time;
  DM.TBFornecedoresFOR_USUARIO.Value:=Apelido;
  DM.TBFornecedores.Post;
  X.Fornecedor:=DM.TBFornecedoresFOR_CODIGO.Value;
  X.FornecedorNome:=DM.TBFornecedoresFOR_NOME.Value;
  DM.TBFornecedores.Close;
  X.Mensagens:=X.Mensagens+['O emitente deste XML foi cadastrado como Fornecedor ('+X.Fornecedor.ToString+').'];
end;

procedure CadastrarUnidade(DM: TDMFirenet; Req: THorseRequest; const Unidade: String; var X: TXMLVenda);
begin
  if Unidade='' then Exit;
  DM.Query1.Close;
  DM.Query1.SQL.Text:='select count(*) from UNIDADES where UNI_CODIGO=:codigo';
  DM.Query1.ParamByName('codigo').AsString:=Unidade;
  DM.Query1.Open;
  if DM.Query1.Fields[0].AsInteger>0 then
  begin
    DM.Query1.Close;
    Exit;
  end;
  DM.Query1.Close;
  DM.TBUnidades.Close;
  DM.TBUnidades.ParamByName('codigo').AsString:=Unidade;
  DM.TBUnidades.Open;
  DM.TBUnidades.Insert;
  DM.TBUnidadesUNI_ATUALIZAR.Value:='S';
  DM.TBUnidadesUNI_CODIGO.Value:=Unidade;
  DM.TBUnidadesUNI_DESCRICAO.Value:=Unidade;
  DM.TBUnidadesUNI_DTCADASTRO.Value:=Date;
  DM.TBUnidadesUNI_HRCADASTRO.Value:=Time;
  DM.TBUnidadesUNI_DTATUALIZACAO.Value:=Date;
  DM.TBUnidadesUNI_HRATUALIZACAO.Value:=Time;
  DM.TBUnidadesUNI_USUARIO.Value:=ApelidoUsuario(Req);
  DM.TBUnidades.Post;
  DM.TBUnidades.Close;
  X.Mensagens:=X.Mensagens+['Unidade '+Unidade+' cadastrada.'];
end;

function LerItem(NFe: TNFe; I: Integer): TItemXML;
//os campos do item do XML (AbrirXML1Click do Firenet).
var
  D: TDetCollectionItem;
  S: String;
begin
  D:=NFe.Det[I];
  Result:=Default(TItemXML);
  Result.Sequencia     :=D.Prod.nItem;
  Result.Codigo        :=D.Prod.cProd;
  Result.Nome          :=Copy(D.Prod.xProd,1,100);
  Result.Unidade       :=UpperCase(Trim(D.Prod.uCom));
  Result.CodigoBarras  :=D.Prod.cEAN;
  Result.ClassFiscal   :=D.Prod.NCM;
  Result.Cest          :=D.Prod.CEST;
  Result.Fci           :=D.Prod.nFCI;
  Result.Cfop          :=StrToIntDef(D.Prod.CFOP,0);
  Result.Excecao       :=StrToIntDef(D.Prod.EXTIPI,0);
  Result.Quantidade    :=D.Prod.qCom;
  Result.ValorUnit     :=D.Prod.vUnCom;
  Result.ValorTotal    :=D.Prod.vProd;
  Result.CstIcms       :=StrToIntDef(CSTICMSToStr(D.Imposto.ICMS.CST),0);
  Result.CstIpi        :=StrToIntDef(CSTIPIToStr(D.Imposto.IPI.CST),0);
  Result.CstPis        :=StrToIntDef(CSTPISToStr(D.Imposto.PIS.CST),0);
  Result.CstCofins     :=StrToIntDef(CSTCOFINSToStr(D.Imposto.COFINS.CST),0);
  Result.AliqCofins    :=D.Imposto.COFINS.pCOFINS;
  Result.AliqCofinsST  :=D.Imposto.COFINSST.pCOFINS;
  Result.AliqIcms      :=D.Imposto.ICMS.pICMS;
  Result.AliqIcmsAdicST:=D.Imposto.ICMS.pMVAST;
  Result.AliqIcmsRed   :=D.Imposto.ICMS.pRedBC;
  Result.AliqIcmsST    :=D.Imposto.ICMS.pICMSST;
  Result.AliqIpi       :=D.Imposto.IPI.pIPI;
  Result.AliqIss       :=D.Imposto.ISSQN.vAliq;
  Result.AliqPis       :=D.Imposto.PIS.pPIS;
  Result.AliqPisST     :=D.Imposto.PISST.pPis;
  if indIncentivoToStr(D.Imposto.ISSQN.indIncentivo)='1' then Result.IncentivoIss:='S' else Result.IncentivoIss:='N';
  Result.IndicadorIss:=Opcao(ISSQNcSitTribToStr(D.Imposto.ISSQN.cSitTrib),
    ['1 - EXIGIVEL','2 - NAO INCIDENCIA','3 - ISENCAO','4 - EXPORTACAO','5 - IMUNIDADE',
     '6 - EXIGIBILIDADE SUSPENSA POR DECISAO JUDICIAL','7 - EXIGIBILIDADE SUSPENSA POR PROCESSO ADM.'],'3 - ISENCAO');
  Result.ModIcms:=Opcao(modBCToStr(D.Imposto.ICMS.modBC),
    ['0 - MARGEM VALOR AGREGADO (%)','1 - PAUTA (VALOR)','2 - PRECO TABELADO MAXIMO (VALOR)','3 - VALOR DA OPERACAO'],
    '0 - MARGEM VALOR AGREGADO (%)');
  Result.ModIcmsST:=Opcao(modBCSTToStr(D.Imposto.ICMS.modBCST),
    ['0 - PRECO TABELADO OU MAXIMO SUGERIDO','1 - LISTA NEGATIVA (VALOR)','2 - LISTA POSITIVA (VALOR)','3 - LISTA NEUTRA (VALOR)',
     '4 - MARGEM VALOR AGREGADO (%)','5 - PAUTA (VALOR)','6 - VALOR DA OPERACAO'],'0 - PRECO TABELADO OU MAXIMO SUGERIDO');
  Result.Origem:=Opcao(OrigToStr(D.Imposto.ICMS.orig),
    ['0 - NACIONAL','1 - ESTRANGEIRA - IMPORTACAO DIRETA','2 - ESTRANGEIRA - ADQUIRIDA NO MERCADO INTERNO',
     '3 - NACIONAL - MERCADORIA OU BEM COM CONTEUDO DE IMPORTACAO SUPERIOR A 40% E INFERIOR OU IGUAL A 70%',
     '4 - NACIONAL - EM CONFORMIDADE COM PROCESSOS PRODUTIVOS BASICOS',
     '5 - NACIONAL - MERCADORIA OU BEM COM CONTEUDO DE IMPORTACAO INFERIOR OU IGUAL A 40%',
     '6 - ESTRANGEIRA - IMPORTACAO DIRETA SEM SIMILAR NACIONAL CONSTANTE EM LISTA DA CAMEX E GAS NATURAL',
     '7 - ESTRANGEIRA - ADQUIRIDA NO MERCADO INTERNO SEM SIMILAR NACIONAL CONSTANTE EM LISTA DA CAMEX E GAS NATURAL',
     '8 - NACIONAL - MERCADORIA OU BEM COM CONTEUDO DE IMPORTACAO SUPERIOR A 70%'],'0 - NACIONAL');
  S:=D.Imposto.ISSQN.cServico;
  Result.TipoIss:=S;
end;

procedure MarcarItens(DM: TDMFirenet; var X: TXMLVenda);
//produto local de cada item (PRODUTOSCODIGOS do fornecedor) e se ele ja esta no pedido.
var
  I: Integer;
begin
  for I:=0 to High(X.Itens) do
  begin
    X.Itens[I].CodigoLocal:=ProdutoDoFornecedor(DM,X.Fornecedor,X.Itens[I].Codigo);
    X.Itens[I].ProdutoNome:='';
    X.Itens[I].TemNoPedido:=False;
    if X.Itens[I].CodigoLocal=0 then Continue;
    DM.Query1.Close;
    DM.Query1.SQL.Text:='select PRO_NOME, (select count(*) from VENDASITENS where VEI_VENDA=:venda and VEI_PRODUTO=PRO_CODIGO) as QTDE '+
                        'from PRODUTOS where PRO_CODIGO=:produto';
    DM.Query1.ParamByName('venda').AsInteger:=DM.TBVendasVED_CODIGO.Value;
    DM.Query1.ParamByName('produto').AsInteger:=X.Itens[I].CodigoLocal;
    DM.Query1.Open;
    X.Itens[I].ProdutoNome:=DM.Query1.FieldByName('PRO_NOME').AsString;
    X.Itens[I].TemNoPedido:=DM.Query1.FieldByName('QTDE').AsInteger>0;
    DM.Query1.Close;
  end;
end;

function LerXML(DM: TDMFirenet; Req: THorseRequest; Cadastrar: Boolean): TXMLVenda;
//le o XML do FormData, confere o emitente com o cliente do pedido (TBVendas aberta) e, com Cadastrar, cadastra o fornecedor e as
//unidades que faltam.
var
  ACBr: TACBrNFe;
  NFe: TNFe;
  I: Integer;
begin
  Result:=Default(TXMLVenda);
  ACBr:=TACBrNFe.Create(nil);
  try
    try
      ACBr.NotasFiscais.LoadFromString(TextoDoArquivo(Req));
    except on ex:Exception do
      raise Exception.Create('Arquivo XML inválido: '+ex.Message);
    end;
    if ACBr.NotasFiscais.Count=0 then
    raise Exception.Create('O arquivo não contém uma NF-e.');
    NFe:=ACBr.NotasFiscais.Items[0].NFe;
    Result.Nome:=NFe.Emit.xNome;
    Result.CNPJ:=Digitos(NFe.Emit.CNPJCPF);
    Result.IE:=NFe.Emit.IE;

    //o emitente tem de ser o cliente do pedido (conferido antes de cadastrar qualquer coisa).
    if Digitos(DM.TBVendasVED_CNPJ.Value)<>Result.CNPJ then
    raise Exception.Create('O emitente do XML ('+Result.Nome+', '+FormatarCPFCNPJ(Result.CNPJ)+') não é o mesmo do pedido de venda selecionado.');

    //os produtos se referenciam ao fornecedor (PRODUTOSCODIGOS).
    Result.Fornecedor:=LocalizarFornecedor(DM,Result.CNPJ,Result.FornecedorNome);
    if (Result.Fornecedor=0) and Cadastrar then
    CadastrarFornecedor(DM,Req,NFe,Result);

    SetLength(Result.Itens,NFe.Det.Count);
    for I:=0 to NFe.Det.Count-1 do
    begin
      Result.Itens[I]:=LerItem(NFe,I);
      if Cadastrar then CadastrarUnidade(DM,Req,Result.Itens[I].Unidade,Result);
    end;
  finally
    ACBr.Free;
  end;
  if Result.Fornecedor=0 then
  raise Exception.Create('O emitente do XML não está cadastrado como fornecedor.');
  MarcarItens(DM,Result);
end;

function RespostaXML(const X: TXMLVenda): TJSONObject;
var
  Dados, Item: TJSONObject;
  Itens, Mensagens: TJSONArray;
  I: TItemXML;
  S: String;
begin
  Dados:=TJSONObject.Create;
  Dados.AddPair('EMITENTE',X.Nome);
  Dados.AddPair('CNPJ',FormatarCPFCNPJ(X.CNPJ));
  Dados.AddPair('IE',X.IE);
  Dados.AddPair('FORNECEDOR',TJSONNumber.Create(X.Fornecedor));
  Dados.AddPair('FOR_NOME',X.FornecedorNome);
  Mensagens:=TJSONArray.Create;
  for S in X.Mensagens do Mensagens.Add(S);
  Dados.AddPair('MENSAGENS',Mensagens);
  Itens:=TJSONArray.Create;
  for I in X.Itens do
  begin
    Item:=TJSONObject.Create;
    Item.AddPair('SEQUENCIA',TJSONNumber.Create(I.Sequencia));
    Item.AddPair('CODIGO',I.Codigo);
    Item.AddPair('NOME',I.Nome);
    Item.AddPair('UNIDADE',I.Unidade);
    Item.AddPair('QUANTIDADE',TJSONNumber.Create(I.Quantidade));
    Item.AddPair('VALORUNIT',TJSONNumber.Create(I.ValorUnit));
    Item.AddPair('VALORTOTAL',TJSONNumber.Create(I.ValorTotal));
    Item.AddPair('CODIGOBARRAS',I.CodigoBarras);
    Item.AddPair('CLASSFISCAL',I.ClassFiscal);
    Item.AddPair('CFOP',TJSONNumber.Create(I.Cfop));
    Item.AddPair('CODIGOLOCAL',TJSONNumber.Create(I.CodigoLocal));
    Item.AddPair('PRO_NOME',I.ProdutoNome);
    if I.TemNoPedido then Item.AddPair('TEMNOPEDIDO','S') else Item.AddPair('TEMNOPEDIDO','N');
    Itens.AddElement(Item);
  end;
  Dados.AddPair('ITENS',Itens);
  Result:=TJSONObject.Create;
  Result.AddPair('erro','N');
  Result.AddPair('msg',Dados);
end;

function ItemDaSequencia(const X: TXMLVenda; Sequencia: Integer): Integer;
var I: Integer;
begin
  for I:=0 to High(X.Itens) do
    if X.Itens[I].Sequencia=Sequencia then Exit(I);
  raise Exception.Create('Item '+Sequencia.ToString+' não encontrado no XML.');
end;

procedure AssociarCodigo(DM: TDMFirenet; Req: THorseRequest; Fornecedor, Produto: Integer; const Codigo: String);
//grava em PRODUTOSCODIGOS o codigo do item no fornecedor para o produto local (se ainda nao houver).
var Apelido: String;
begin
  DM.Query1.Close;
  DM.Query1.SQL.Text:='select count(*) from PRODUTOSCODIGOS where PCO_FORNECEDOR=:fornecedor and PCO_CODIGOFORNECEDOR=:codigo';
  DM.Query1.ParamByName('fornecedor').AsInteger:=Fornecedor;
  DM.Query1.ParamByName('codigo').AsString:=Codigo;
  DM.Query1.Open;
  if DM.Query1.Fields[0].AsInteger>0 then
  begin
    DM.Query1.Close;
    Exit;
  end;
  DM.Query1.Close;
  Apelido:=ApelidoUsuario(Req);
  DM.TBProdutosCodigos.Close;
  DM.TBProdutosCodigos.ParamByName('PRO_CODIGO').AsInteger:=Produto;
  DM.TBProdutosCodigos.Open;
  DM.TBProdutosCodigos.Insert;
  DM.TBProdutosCodigosPCO_PRODUTO.Value:=Produto;
  DM.TBProdutosCodigosPCO_FORNECEDOR.Value:=Fornecedor;
  DM.TBProdutosCodigosPCO_CODIGOFORNECEDOR.Value:=Codigo;
  DM.TBProdutosCodigosPCO_DTCADASTRO.Value:=Date;
  DM.TBProdutosCodigosPCO_HRCADASTRO.Value:=Time;
  DM.TBProdutosCodigosPCO_DTATUALIZACAO.Value:=Date;
  DM.TBProdutosCodigosPCO_HRATUALIZACAO.Value:=Time;
  DM.TBProdutosCodigosPCO_USUARIO.Value:=Apelido;
  DM.TBProdutosCodigos.Post;
  DM.TBProdutosCodigos.Close;
end;

function CadastrarProduto(DM: TDMFirenet; Req: THorseRequest; const I: TItemXML; const Opcoes: TOpcoesProdutoXML): Integer;
//CadastrarProduto do FormVendasImportarXML: padroes do TBProdutosAfterInsert do Firenet, os dados do item e a associacao do codigo
//do fornecedor. Devolve o PRO_CODIGO.
var Apelido: String;
begin
  Apelido:=ApelidoUsuario(Req);
  DM.TBTabPreco.Close;
  DM.TBTabPreco.ParamByName('codigo').AsInteger:=1;
  DM.TBTabPreco.Open;

  DM.TBProdutos.Close;
  DM.TBProdutos.ParamByName('codigo').AsInteger:=0;
  DM.TBProdutos.Open;
  DM.TBProdutos.Insert;
  {$REGION 'Padroes do TBProdutosAfterInsert do Firenet'}
  DM.TBProdutosPRO_ALTURA.Value:=0;
  DM.TBProdutosPRO_ATUALIZAR.Value:='S';
  DM.TBProdutosPRO_ATUALIZATABELA.Value:='S';
  DM.TBProdutosPRO_ALIQOUTROS.Value:=0;
  DM.TBProdutosPRO_CFOP.Value:=DM.TBParametrosPAR_CFOPPADRAO.Value;
  DM.TBProdutosPRO_CFOPFORA.Value:=DM.TBParametrosPAR_CFOPFORAPADRAO.Value;
  DM.TBProdutosPRO_COMISSAO.Value:=0;
  DM.TBProdutosPRO_COMPOEBASEICMSST.Value:='N';
  DM.TBProdutosPRO_COMPOSTO.Value:='N';
  DM.TBProdutosPRO_CONVERSAO.Value:=1;
  DM.TBProdutosPRO_CUBICO.Value:=0;
  DM.TBProdutosPRO_DESCMAX.Value:=DM.TBParametrosPAR_DESCMAXPADRAO.Value;
  DM.TBProdutosPRO_ENQUADRAMENTOIPI.Value:=DM.TBParametrosPAR_ENQUADRAMENTOIPI.Value;
  DM.TBProdutosPRO_ESTOQUEMIN.Value:=0;
  DM.TBProdutosPRO_ESTOQUEMAX.Value:=0;
  DM.TBProdutosPRO_ESTOQUEATUAL.Value:=0;
  DM.TBProdutosPRO_FAMILIA.Value:=DM.TBParametrosPAR_PROFAMILIA.Value;
  DM.TBProdutosPRO_FORNECEDOR.Value:=DM.TBParametrosPAR_PROFORNECEDOR.Value;
  DM.TBProdutosPRO_GENERO.Value:=96;
  DM.TBProdutosPRO_GRUPO.Value:=DM.TBParametrosPAR_PROGRUPO.Value;
  DM.TBProdutosPRO_ICMSALIQUOTAPOR.Value:='E';
  DM.TBProdutosPRO_INTERNET.Value:='S';
  DM.TBProdutosPRO_LARGURA.Value:=0;
  DM.TBProdutosPRO_MARCA.Value:=DM.TBParametrosPAR_PROMARCA.Value;
  DM.TBProdutosPRO_MARGEM.Value:=DM.TBParametrosPAR_MARGEMPADRAO.Value;
  DM.TBProdutosPRO_MARGEM1.Value:=DM.TBTabPrecoTAB_MARGEM1.Value;
  DM.TBProdutosPRO_MARGEM2.Value:=DM.TBTabPrecoTAB_MARGEM2.Value;
  DM.TBProdutosPRO_MARGEM3.Value:=DM.TBTabPrecoTAB_MARGEM3.Value;
  DM.TBProdutosPRO_MARGEM4.Value:=DM.TBTabPrecoTAB_MARGEM4.Value;
  DM.TBProdutosPRO_MARGEM5.Value:=DM.TBTabPrecoTAB_MARGEM5.Value;
  DM.TBProdutosPRO_MARGEM6.Value:=DM.TBTabPrecoTAB_MARGEM6.Value;
  DM.TBProdutosPRO_MARKUP.Value:=1;
  DM.TBProdutosPRO_MARKUPCODIGO.Value:=0;
  DM.TBProdutosPRO_OFERTA.Value:='N';
  DM.TBProdutosPRO_PESAVEL.Value:='N';
  DM.TBProdutosPRO_PESO.Value:=0;
  DM.TBProdutosPRO_PRECOCUSTOCOMP.Value:=0;
  DM.TBProdutosPRO_PRECOVENDA.Value:=0;
  DM.TBProdutosPRO_PRODUCAO.Value:='T';
  DM.TBProdutosPRO_PRODUTOREAL.Value:=0;
  DM.TBProdutosPRO_PROFUNDIDADE.Value:=0;
  DM.TBProdutosPRO_REGRAFISCAL.Value:=DM.TBParametrosPAR_REGRAFISCALPADRAO.Value;
  DM.TBProdutosPRO_STATUS.Value:='A';
  DM.TBProdutosPRO_SUBSTITUICAOTRIB.Value:='N';
  DM.TBProdutosPRO_TABPRECO1.Value:=DM.TBTabPrecoTAB_DESCRICAO1.Value;
  DM.TBProdutosPRO_TABPRECO2.Value:=DM.TBTabPrecoTAB_DESCRICAO2.Value;
  DM.TBProdutosPRO_TABPRECO3.Value:=DM.TBTabPrecoTAB_DESCRICAO3.Value;
  DM.TBProdutosPRO_TABPRECO4.Value:=DM.TBTabPrecoTAB_DESCRICAO4.Value;
  DM.TBProdutosPRO_TABPRECO5.Value:=DM.TBTabPrecoTAB_DESCRICAO5.Value;
  DM.TBProdutosPRO_TABPRECO6.Value:=DM.TBTabPrecoTAB_DESCRICAO6.Value;
  DM.TBProdutosPRO_TIPO.Value:='P';
  DM.TBProdutosPRO_TIPOITEM.Value:='00 - MERCADORIA PARA REVENDA';
  DM.TBProdutosPRO_TROCA.Value:='N';
  DM.TBProdutosPRO_TRIBUTO.Value:='II';
  DM.TBProdutosPRO_UNIDADE.Value:=DM.TBParametrosPAR_PROUNIDADE.Value; //como no Firenet (nao a unidade do XML).
  {$ENDREGION}
  {$REGION 'Dados do item do XML'}
  DM.TBProdutosPRO_ALIQCOFINS.Value:=I.AliqCofins;
  DM.TBProdutosPRO_ALIQCOFINSST.Value:=I.AliqCofinsST;
  DM.TBProdutosPRO_ALIQICMS.Value:=I.AliqIcms;
  DM.TBProdutosPRO_ALIQICMSADICST.Value:=I.AliqIcmsAdicST;
  DM.TBProdutosPRO_ALIQICMSST.Value:=I.AliqIcmsST;
  DM.TBProdutosPRO_ALIQICMSRED.Value:=I.AliqIcmsRed;
  DM.TBProdutosPRO_ALIQIPI.Value:=I.AliqIpi;
  DM.TBProdutosPRO_ALIQISS.Value:=I.AliqIss;
  DM.TBProdutosPRO_ALIQPIS.Value:=I.AliqPis;
  DM.TBProdutosPRO_ALIQPISST.Value:=I.AliqPisST;
  DM.TBProdutosPRO_CEST.Value:=I.Cest;
  DM.TBProdutosPRO_CLASSFISCAL.Value:=I.ClassFiscal;
  if (I.CodigoBarras<>'SEM GTIN') and (I.CodigoBarras<>'') then
  DM.TBProdutosPRO_CODIGOBARRAS.Value:=I.CodigoBarras;
  DM.TBProdutosPRO_CODIGOFAB.Value:=Copy(I.Codigo,1,DM.TBProdutosPRO_CODIGOFAB.Size);
  DM.TBProdutosPRO_COMPOEBASEICMS.Value:='S';
  DM.TBProdutosPRO_CSTCOFINS.Value:=I.CstCofins;
  DM.TBProdutosPRO_CSTICMS.Value:=I.CstIcms;
  DM.TBProdutosPRO_CSTIPI.Value:=I.CstIpi;
  DM.TBProdutosPRO_CSTPIS.Value:=I.CstPis;
  DM.TBProdutosPRO_EXCECAO.Value:=I.Excecao;
  DM.TBProdutosPRO_INCENTIVOISS.Value:=I.IncentivoIss;
  DM.TBProdutosPRO_INDICADORISS.Value:=I.IndicadorIss;
  DM.TBProdutosPRO_MODICMS.Value:=I.ModIcms;
  DM.TBProdutosPRO_MODICMSST.Value:=I.ModIcmsST;
  DM.TBProdutosPRO_NOME.Value:=Trim(I.Nome);
  DM.TBProdutosPRO_ORIGEM.Value:=I.Origem;
  DM.TBProdutosPRO_PRECOCUSTO.Value:=I.ValorUnit; //custo = valor unitario do XML.
  {$ENDREGION}
  //opcoes da importacao de produtos (FormProdutosImportar): familia/grupo/marca do item, fornecedor e unidade do XML.
  if Opcoes.Familia<>0 then DM.TBProdutosPRO_FAMILIA.Value:=Opcoes.Familia;
  if Opcoes.Grupo<>0 then DM.TBProdutosPRO_GRUPO.Value:=Opcoes.Grupo;
  if Opcoes.Marca<>0 then DM.TBProdutosPRO_MARCA.Value:=Opcoes.Marca;
  if Opcoes.Fornecedor<>0 then DM.TBProdutosPRO_FORNECEDOR.Value:=Opcoes.Fornecedor;
  if Opcoes.UnidadeDoXML and (I.Unidade<>'') then DM.TBProdutosPRO_UNIDADE.Value:=Copy(I.Unidade,1,DM.TBProdutosPRO_UNIDADE.Size);
  DM.TBProdutosPRO_DTCADASTRO.Value:=Date;
  DM.TBProdutosPRO_HRCADASTRO.Value:=Time;
  DM.TBProdutosPRO_DTATUALIZACAO.Value:=Date;
  DM.TBProdutosPRO_HRATUALIZACAO.Value:=Time;
  DM.TBProdutosPRO_USUARIO.Value:=Apelido;
  DM.TBProdutos.Post;
  Result:=DM.TBProdutosPRO_CODIGO.Value;
  DM.TBProdutos.Close;
  DM.TBTabPreco.Close;

  CriarAlmoxarifados(DM,Result);
end;

procedure SelecionarProduto(DM: TDMFirenet);
//SelecionarProduto do FormVendasItens do Firenet: os dados do produto (TBProdutos aberta) no item novo (TBVendasItens em insercao).
var Tabela: String;
begin
  DM.TBAliquotas.Close;
  DM.TBAliquotas.ParamByName('codigo').AsString:=DM.TBVendasVED_ESTADO.Value;
  DM.TBAliquotas.Open;
  DM.TBVendasItensVEI_ALIQCOFINS.Value:=DM.TBProdutosPRO_ALIQCOFINS.Value;
  DM.TBVendasItensVEI_ALIQCOFINSST.Value:=DM.TBProdutosPRO_ALIQCOFINSST.Value;
  DM.TBVendasItensVEI_ALIQFCP.Value:=DM.TBAliquotasALI_ALIQFCP.Value;
  DM.TBVendasItensVEI_ALIQFCPST.Value:=DM.TBAliquotasALI_ALIQFCPST.Value;
  if DM.TBProdutosPRO_ICMSALIQUOTAPOR.Value='E' then
  begin
    DM.TBVendasItensVEI_ALIQICMS.Value:=DM.TBAliquotasALI_ALIQUOTA.Value;
    DM.TBVendasItensVEI_ALIQICMSADICST.Value:=DM.TBAliquotasALI_ALIQICMSADICST.Value;
    DM.TBVendasItensVEI_ALIQICMSRED.Value:=DM.TBAliquotasALI_ALIQICMSRED.Value;
    DM.TBVendasItensVEI_ALIQICMSST.Value:=DM.TBAliquotasALI_ALIQICMSST.Value;
  end else
  begin
    DM.TBVendasItensVEI_ALIQICMS.Value:=DM.TBProdutosPRO_ALIQICMS.Value;
    DM.TBVendasItensVEI_ALIQICMSADICST.Value:=DM.TBProdutosPRO_ALIQICMSADICST.Value;
    DM.TBVendasItensVEI_ALIQICMSRED.Value:=DM.TBProdutosPRO_ALIQICMSRED.Value;
    DM.TBVendasItensVEI_ALIQICMSST.Value:=DM.TBProdutosPRO_ALIQICMSST.Value;
  end;
  DM.TBVendasItensVEI_ALIQICMSINTER.Value:=DM.TBAliquotasALI_ALIQICMSINTER.Value;
  DM.TBVendasItensVEI_ALIQICMSINTERPART.Value:=DM.TBAliquotasALI_ALIQICMSINTERPART.Value;
  DM.TBVendasItensVEI_ALIQIPI.Value:=DM.TBProdutosPRO_ALIQIPI.Value;
  DM.TBVendasItensVEI_ALIQISS.Value:=DM.TBProdutosPRO_ALIQISS.Value;
  DM.TBVendasItensVEI_ALIQPIS.Value:=DM.TBProdutosPRO_ALIQPIS.Value;
  DM.TBVendasItensVEI_ALIQPISST.Value:=DM.TBProdutosPRO_ALIQPISST.Value;
  DM.TBVendasItensVEI_BENEFICIO.Value:=DM.TBProdutosPRO_BENEFICIO.Value;
  if DM.TBParametrosPAR_CFOPPRODUTO.Value='S' then //se for 'N', mantem o da capa (AfterInsert dos itens).
  begin
    if DM.TBVendasVED_ESTADO.Value=DM.TBEmpresaEMP_ESTADO.Value then
    DM.TBVendasItensVEI_CFOP.Value:=DM.TBProdutosPRO_CFOP.Value else
    DM.TBVendasItensVEI_CFOP.Value:=DM.TBProdutosPRO_CFOPFORA.Value;
  end;
  DM.TBVendasItensVEI_CEST.Value:=DM.TBProdutosPRO_CEST.Value;
  DM.TBVendasItensVEI_CLASSFISCAL.Value:=DM.TBProdutosPRO_CLASSFISCAL.Value;
  DM.TBVendasItensVEI_CODIGOBARRAS.Value:=DM.TBProdutosPRO_CODIGOBARRAS.Value;
  DM.TBVendasItensVEI_CODIGOFAB.Value:=DM.TBProdutosPRO_CODIGOFAB.Value;
  if DM.TBParametrosPAR_COMISSAOPOR.Value='V' then //comissao do vendedor (capa) ou do produto.
  begin
    DM.TBVendasItensVEI_COMISSAO.Value:=DM.TBVendasVED_COMISSAO.Value;
    DM.TBVendasItensVEI_COMISSAOREP.Value:=DM.TBVendasVED_COMISSAOREP.Value
  end else
  begin
    DM.TBVendasItensVEI_COMISSAO.Value:=DM.TBProdutosPRO_COMISSAO.Value;
    DM.TBVendasItensVEI_COMISSAOREP.Value:=DM.TBProdutosPRO_COMISSAO.Value;
  end;
  DM.TBVendasItensVEI_COMPOEBASEICMS.Value:=DM.TBProdutosPRO_COMPOEBASEICMS.Value;
  DM.TBVendasItensVEI_COMPOEBASEICMSST.Value:=DM.TBProdutosPRO_COMPOEBASEICMSST.Value;
  DM.TBVendasItensVEI_CONVERSAO.Value:=DM.TBProdutosPRO_CONVERSAO.Value;
  DM.TBVendasItensVEI_CSTCOFINS.Value:=DM.TBProdutosPRO_CSTCOFINS.Value;
  DM.TBVendasItensVEI_CSTICMS.Value:=DM.TBProdutosPRO_CSTICMS.Value;
  DM.TBVendasItensVEI_CSTIPI.Value:=DM.TBProdutosPRO_CSTIPI.Value;
  DM.TBVendasItensVEI_CSTPIS.Value:=DM.TBProdutosPRO_CSTPIS.Value;
  DM.TBVendasItensVEI_DESCMAX.Value:=DM.TBProdutosPRO_DESCMAX.Value;
  if DM.TBParametrosPAR_DESCONTOPORCLIENTE.Value='S' then //desconto por cliente ou por condicao.
  begin
    if DM.TBVendasVED_DESCPORCCLIENTE.Value > DM.TBProdutosPRO_DESCMAX.Value then
    DM.TBVendasItensVEI_DESCPORC.Value:=DM.TBProdutosPRO_DESCMAX.Value;
  end else
  begin
    if DM.TBVendasVED_DESCPORCCONDICAO.Value > DM.TBProdutosPRO_DESCMAX.Value then
    DM.TBVendasItensVEI_DESCPORC.Value:=DM.TBProdutosPRO_DESCMAX.Value;
  end;
  DM.TBVendasItensVEI_DESCRICAO.Value:=DM.TBProdutosPRO_NOME.Value;
  DM.TBVendasItensVEI_ENQUADRAMENTOIPI.Value:=DM.TBProdutosPRO_ENQUADRAMENTOIPI.Value;
  DM.TBVendasItensVEI_FCI.Value:=DM.TBProdutosPRO_FCI.Value;
  DM.TBVendasItensVEI_INCENTIVOISS.Value:=DM.TBProdutosPRO_INCENTIVOISS.Value;
  DM.TBVendasItensVEI_INDICADORISS.Value:=DM.TBProdutosPRO_INDICADORISS.Value;
  DM.TBVendasItensVEI_INFOADICIONAL.Value:=DM.TBProdutosPRO_OBSERVACOES.Value;
  DM.TBVendasItensVEI_LOCALIZACAO.Value:=DM.TBProdutosPRO_LOCALIZACAO.Value;
  DM.TBVendasItensVEI_MODICMS.Value:=DM.TBProdutosPRO_MODICMS.Value;
  DM.TBVendasItensVEI_MODICMSST.Value:=DM.TBProdutosPRO_MODICMSST.Value;
  DM.TBVendasItensVEI_ORIGEM.Value:=DM.TBProdutosPRO_ORIGEM.Value;
  DM.TBVendasItensVEI_PESO.Value:=DM.TBProdutosPRO_PESO.Value;
  DM.TBVendasItensVEI_PRECOCUSTO.Value:=DM.TBProdutosPRO_PRECOCUSTO.Value;
  DM.TBVendasItensVEI_PRODUTO.Value:=DM.TBProdutosPRO_CODIGO.Value;
  DM.TBVendasItensVEI_PRODUTOREAL.Value:=DM.TBProdutosPRO_PRODUTOREAL.Value;
  DM.TBVendasItensVEI_TIPO.Value:=DM.TBProdutosPRO_TIPO.Value;
  DM.TBVendasItensVEI_TIPOISS.Value:=DM.TBProdutosPRO_TIPOISS.Value;
  DM.TBVendasItensVEI_UNIDADE.Value:=DM.TBProdutosPRO_UNIDADE.Value;
  //preco pela tabela de preco da capa (VED_TABELAPRECO, que vem do cliente): V = preco de venda, 1 a 6 = tabelas.
  Tabela:=Trim(DM.TBVendasVED_TABELAPRECO.Value);
  if Tabela='1' then DM.TBVendasItensVEI_VALORUNIT.Value:=DM.TBProdutosPRO_PRECO1.Value else
  if Tabela='2' then DM.TBVendasItensVEI_VALORUNIT.Value:=DM.TBProdutosPRO_PRECO2.Value else
  if Tabela='3' then DM.TBVendasItensVEI_VALORUNIT.Value:=DM.TBProdutosPRO_PRECO3.Value else
  if Tabela='4' then DM.TBVendasItensVEI_VALORUNIT.Value:=DM.TBProdutosPRO_PRECO4.Value else
  if Tabela='5' then DM.TBVendasItensVEI_VALORUNIT.Value:=DM.TBProdutosPRO_PRECO5.Value else
  if Tabela='6' then DM.TBVendasItensVEI_VALORUNIT.Value:=DM.TBProdutosPRO_PRECO6.Value else
  DM.TBVendasItensVEI_VALORUNIT.Value:=DM.TBProdutosPRO_PRECOVENDA.Value;

  //reforma tributaria: regra fiscal do produto (IBS UF pela tabela de aliquotas).
  DM.TBRegrasFiscais.Close;
  DM.TBRegrasFiscais.ParamByName('codigo').AsInteger:=DM.TBProdutosPRO_REGRAFISCAL.Value;
  DM.TBRegrasFiscais.Open;
  DM.TBVendasItensVEI_ALIQCBS.Value:=DM.TBRegrasFiscaisRGF_ALIQCBS.Value;
  DM.TBVendasItensVEI_ALIQCBSRED.Value:=DM.TBRegrasFiscaisCLT_ALIQCBSRED_IC.Value;
  DM.TBVendasItensVEI_ALIQIBSMUN.Value:=DM.TBRegrasFiscaisRGF_ALIQIBSMUN.Value;
  DM.TBVendasItensVEI_ALIQIBSMUNRED.Value:=DM.TBRegrasFiscaisCLT_ALIQIBSRED_IC.Value;
  DM.TBVendasItensVEI_ALIQIBSUF.Value:=DM.TBAliquotasALI_ALIQIBSUF.Value;
  DM.TBVendasItensVEI_ALIQIBSUFRED.Value:=DM.TBRegrasFiscaisCLT_ALIQIBSRED_IC.Value;
  DM.TBVendasItensVEI_ALIQIS.Value:=DM.TBRegrasFiscaisRGF_ALIQIS.Value;
  DM.TBVendasItensVEI_CLASSTRIBIBSCBS.Value:=DM.TBRegrasFiscaisRGF_CLASSTRIBIBSCBS.Value;
  DM.TBVendasItensVEI_CLASSTRIBIS.Value:=DM.TBRegrasFiscaisRGF_CLASSTRIBIS.Value;
  DM.TBVendasItensVEI_CSTIBSCBS.Value:=Copy(DM.TBRegrasFiscaisRGF_CLASSTRIBIBSCBS.Value,1,3);
  DM.TBVendasItensVEI_CSTIS.Value:=Copy(DM.TBRegrasFiscaisRGF_CLASSTRIBIS.Value,1,3);
  DM.TBVendasItensVEI_IBSCREDITOPRES.Value:=DM.TBRegrasFiscaisRGF_CREDITOPRES.Value;
  DM.TBRegrasFiscais.Close;
end;

function AtualizarPedido(DM: TDMFirenet; const X: TXMLVenda; out SemProduto: Boolean): Integer;
//AtualizarPedidoConformeXML1Click: o item com produto local que ja esta no pedido recebe quantidade, unidade e valores do XML; o que
//nao esta e incluido com os dados do produto (SelecionarProduto) e a quantidade e o valor do XML. Item sem produto local fica de fora.
var
  I: TItemXML;
begin
  Result:=0;
  SemProduto:=False;
  DM.TBVendasItens.Open;
  for I in X.Itens do
  begin
    if I.CodigoLocal=0 then
    begin
      SemProduto:=True;
      Continue;
    end;
    DM.TBProdutos.Close;
    DM.TBProdutos.ParamByName('codigo').AsInteger:=I.CodigoLocal;
    DM.TBProdutos.Open;
    if DM.TBProdutos.IsEmpty then
    begin
      SemProduto:=True;
      Continue;
    end;
    if DM.TBVendasItens.Locate('VEI_PRODUTO',I.CodigoLocal,[]) then
    begin
      DM.TBVendasItens.Edit;
      DM.TBVendasItensVEI_DESCRICAO.Value:=DM.TBProdutosPRO_NOME.Value;
      DM.TBVendasItensVEI_PRODUTO.Value:=I.CodigoLocal;
      DM.TBVendasItensVEI_QUANTIDADE.Value:=I.Quantidade;
      if I.Unidade<>'' then DM.TBVendasItensVEI_UNIDADE.Value:=I.Unidade;
      DM.TBVendasItensVEI_VALORTOTAL.Value:=I.ValorTotal;
      DM.TBVendasItensVEI_VALORTOTALBRUTO.Value:=I.ValorTotal;
      DM.TBVendasItensVEI_VALORUNIT.Value:=I.ValorUnit;
      DM.TBVendasItens.Post;
    end else
    begin
      DM.TBVendasItens.Insert;
      SelecionarProduto(DM);
      DM.TBVendasItensVEI_ALMOXARIFADO.Value:=DM.TBParametrosPAR_ALMOXARIFADOPADRAO.Value;
      DM.TBVendasItensVEI_QUANTIDADE.Value:=I.Quantidade;
      DM.TBVendasItensVEI_VALORUNIT.Value:=I.ValorUnit;
      DM.TBVendasItensVEI_VENDA.Value:=DM.TBVendasVED_CODIGO.Value;
      DM.TBVendasItens.Post;
    end;
    Inc(Result);
  end;
  DM.TBVendasItens.Close;
  DM.TBProdutos.Close;
end;

function ImportarXML(DM: TDMFirenet; Req: THorseRequest; const Operacao: String; Visualizar: TVisualizarVenda): TJSONObject;
var
  VED_CODIGO, Sequencia, Produto, Indice, Cadastrados, Alterados: Integer;
  X: TXMLVenda;
  SemProduto: Boolean;
  I: Integer;
begin
  try
    VED_CODIGO:=SoNumeros(Req.ContentFields.Field('VED_CODIGO').AsString);
    FormMain.Logar(PrefixLog+'('+Operacao+') '+VED_CODIGO.ToString);
    AbrirVenda(DM,VED_CODIGO);
    DM.AbrirEmpresaParametros;

    if Operacao='xmlabrir' then
    begin
      X:=LerXML(DM,Req,True);
      Result:=RespostaXML(X);
    end else

    if Operacao='xmlassociar' then
    begin
      X:=LerXML(DM,Req,False);
      Sequencia:=SoNumeros(Req.ContentFields.Field('SEQUENCIA').AsString);
      Produto:=SoNumeros(Req.ContentFields.Field('PRO_CODIGO').AsString);
      Indice:=ItemDaSequencia(X,Sequencia);
      if X.Itens[Indice].CodigoLocal<>0 then
      raise Exception.Create('Já foi encontrado um produto associado a este item.');
      DM.Query1.Close;
      DM.Query1.SQL.Text:='select count(*) from PRODUTOS where PRO_CODIGO=:codigo';
      DM.Query1.ParamByName('codigo').AsInteger:=Produto;
      DM.Query1.Open;
      if DM.Query1.Fields[0].AsInteger=0 then
      raise Exception.Create('Produto não encontrado.');
      DM.Query1.Close;
      AssociarCodigo(DM,Req,X.Fornecedor,Produto,X.Itens[Indice].Codigo);
      MarcarItens(DM,X);
      Result:=RespostaXML(X);
    end else

    if Operacao='xmlcadastrar' then
    begin
      X:=LerXML(DM,Req,False);
      Cadastrados:=0;
      Indice:=-1;
      if UpperCase(Req.ContentFields.Field('TODOS').AsString)<>'S' then
      begin
        Indice:=ItemDaSequencia(X,SoNumeros(Req.ContentFields.Field('SEQUENCIA').AsString));
        if X.Itens[Indice].CodigoLocal>0 then
        raise Exception.Create('Este produto já está cadastrado e tem o código '+X.Itens[Indice].CodigoLocal.ToString+'.');
      end;
      for I:=0 to High(X.Itens) do
      begin
        if (UpperCase(Req.ContentFields.Field('TODOS').AsString)<>'S') and (I<>Indice) then Continue;
        //de novo pelo codigo do fornecedor: o XML pode ter o mesmo produto em mais de um item.
        X.Itens[I].CodigoLocal:=ProdutoDoFornecedor(DM,X.Fornecedor,X.Itens[I].Codigo);
        if X.Itens[I].CodigoLocal>0 then Continue;
        Produto:=CadastrarProduto(DM,Req,X.Itens[I],Default(TOpcoesProdutoXML));
        AssociarCodigo(DM,Req,X.Fornecedor,Produto,X.Itens[I].Codigo);
        Inc(Cadastrados);
      end;
      MarcarItens(DM,X);
      X.Mensagens:=X.Mensagens+[Cadastrados.ToString+' produto(s) cadastrado(s).'];
      Result:=RespostaXML(X);
    end else

    if Operacao='xmlatualizar' then
    begin
      X:=LerXML(DM,Req,False);
      Alterados:=AtualizarPedido(DM,X,SemProduto);
      DM.CalcularTotaisVenda(True);
      DM.TBVendas.Close;
      FormMain.Logar(PrefixLog+'(xmlatualizar) '+VED_CODIGO.ToString+': '+Alterados.ToString+' itens');
      Result:=Visualizar(DM,Req); //req contem VED_CODIGO.
      if SemProduto then
      Result.AddPair('aviso','Atualização feita com sucesso, mas existem produtos no XML que não foram encontrados no cadastro de produtos. '+
                             'Verifique os itens sem "Produto Local".') else
      Result.AddPair('aviso','Atualização feita com sucesso.');
    end else

    raise Exception.Create('Operação inválida: '+Operacao);

  except on ex:Exception do
    begin
      FormMain.Logar(PrefixLog+'('+Operacao+') exception: '+ex.Message);
      Result:=RetornoErro(ex.Message);
    end;
  end;
end;

end.
