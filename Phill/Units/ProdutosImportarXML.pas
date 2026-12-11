//Atualizacoes:
//2026.12.08 - Criada: importar produtos de um XML de NF-e (FormProdutosImportar do Firenet), ops importar* de firenet/produtos.
unit ProdutosImportarXML;

//##############################################################################
// FormProdutosImportar do Firenet. O XML vem do computador do usuario em     //
// cada op (nada fica no servidor; o Phill nao guarda estado). Usa as funcoes //
// da importacao no pedido de venda (VendasImportarXML).                      //
//   importarabrir     AbrirXML1Click: cadastra o emitente como cliente e     //
//                     como fornecedor se faltar (pelo CNPJ ou pelo nome,     //
//                     como no Firenet), as unidades que faltam, e devolve os //
//                     itens com o produto local (PRODUTOSCODIGOS) e a        //
//                     familia/grupo/marca (do produto ou dos parametros).    //
//   importarassociar  InformarOProdutoLocal1Click: SEQUENCIA + PRO_CODIGO.   //
//   importarcadastrar CadastrarProdutoSelecionado/CadastrarTodosOsProdutos:  //
//                     SEQUENCIA ou TODOS=S, e ITENS (JSON) com o que o       //
//                     usuario mudou na tela: [{SEQUENCIA, NOME, FAMILIA,     //
//                     GRUPO, MARCA}].                                        //
//   importaralterar   AlterarFamilia/Grupo/Marca e DBGrid1DblClick no item   //
//                     ja cadastrado: PRO_CODIGO + PRO_NOME, PRO_FAMILIA,     //
//                     PRO_GRUPO ou PRO_MARCA (os que vierem).                //
// Produto novo: como o CadastrarProduto do Firenet (unidade do XML,          //
// fornecedor do XML, familia/grupo/marca do item, custo = valor unitario).   //
//##############################################################################

interface

uses System.SysUtils, System.JSON, Horse, DataModFirenet;

function ImportarProdutos(DM: TDMFirenet; Req: THorseRequest; const Operacao: String): TJSONObject;

implementation
uses System.Classes, System.Generics.Collections, ACBrNFe, ACBrNFe.Classes, Main, Funcoes, VendasImportarXML, Firenet.Clientes;

const
  PrefixLog='PRODUTOS.IMPORTARXML: ';

type
  TAjusteItem=record
    Nome: String;
    Familia, Grupo, Marca: Integer;
  end;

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

procedure CadastrarCliente(DM: TDMFirenet; Req: THorseRequest; NFe: TNFe; var X: TXMLVenda; out Codigo: Integer; out Nome: String);
//o emitente como cliente: padroes do TBClientesAfterInsert do Firenet e os dados do emitente (AbrirXML1Click).
var Apelido: String;
begin
  Apelido:=ApelidoUsuario(Req);
  DM.TBClientes.Close;
  DM.TBClientes.ParamByName('codigo').AsInteger:=0;
  DM.TBClientes.Open;
  DM.TBClientes.Insert;
  {$REGION 'TBClientesAfterInsert do Firenet'}
  DM.TBClientesCLI_ATIVIDADE.Value:=DM.TBParametrosPAR_CLI_ATIVIDADE.Value;
  DM.TBClientesCLI_ATUALIZAR.Value:='S';
  DM.TBClientesCLI_BLOQUEARVENDA.Value:=DM.TBParametrosPAR_CLI_BLOQUEARVENDA.Value;
  DM.TBClientesCLI_CLASSIFICACAO.Value:='A';
  DM.TBClientesCLI_CONDICAO.Value:=DM.TBParametrosPAR_CONDICAOPADRAO.Value;
  DM.TBClientesCLI_CONTRIBUINTEICMS.Value:='9 - NAO CONTRIBUINTE';
  DM.TBClientesCLI_DESCONTO.Value:=0;
  DM.TBClientesCLI_DIACOBRANCA.Value:=1;
  DM.TBClientesCLI_ENQUADRAMENTO.Value:='SIMPLES NACIONAL';
  DM.TBClientesCLI_ESTADOCIVIL.Value:='NAO TEM';
  DM.TBClientesCLI_FONE1.Value:=DM.TBParametrosPAR_DDDPADRAO.Value;
  DM.TBClientesCLI_FONE2.Value:=DM.TBParametrosPAR_DDDPADRAO.Value;
  DM.TBClientesCLI_FONE3.Value:=DM.TBParametrosPAR_DDDPADRAO.Value;
  DM.TBClientesCLI_FRETE.Value:=DM.TBParametrosPAR_FRETEPORCONTA.Value;
  DM.TBClientesCLI_LIMITECREDITO.Value:=DM.TBParametrosPAR_LIMITECREDITO.Value;
  DM.TBClientesCLI_LOCALESTUDA.Value:=DM.TBParametrosPAR_LOCALESTUDAPADRAO.Value;
  DM.TBClientesCLI_LOCALTRABALHO.Value:=DM.TBParametrosPAR_LOCALPADRAO.Value;
  DM.TBClientesCLI_MAILING.Value:=DM.TBParametrosPAR_CLI_MAILING.Value;
  DM.TBClientesCLI_MENSALISTA.Value:='N';
  DM.TBClientesCLI_PASSWORD.Value:=SenhaMD5('RUNTIME');
  DM.TBClientesCLI_PONTOS.Value:=0;
  DM.TBClientesCLI_RECEBEAVISOS.Value:='S';
  DM.TBClientesCLI_REPOSICOES.Value:=0;
  DM.TBClientesCLI_SEXO.Value:='-';
  DM.TBClientesCLI_STATUS.Value:='A';
  DM.TBClientesCLI_TABELAPRECO.Value:='V';
  DM.TBClientesCLI_TAXA.Value:=DM.TBParametrosPAR_TAXAPADRAO.Value;
  DM.TBClientesCLI_TELEVENDA.Value:=DM.TBParametrosPAR_CLI_TELEVENDA.Value;
  DM.TBClientesCLI_TIPOCLIENTE.Value:='C';
  DM.TBClientesCLI_TIPOCONSUMIDOR.Value:=DM.TBParametrosPAR_NFETIPOCONSUMIDOR.Value;
  DM.TBClientesCLI_TRANSPORTADORA.Value:=DM.TBParametrosPAR_TRANSPORTADORAPADRAO.Value;
  DM.TBClientesCLI_VENDEDOR.Value:=DM.TBParametrosPAR_CLI_VENDEDOR.Value;
  {$ENDREGION}
  {$REGION 'Dados do emitente'}
  if Length(X.CNPJ)=11 then
  begin
    DM.TBClientesCLI_TIPOPESSOA.Value:='F';
    DM.TBClientesCLI_CPF.Value:=FormatarCPFCNPJ(X.CNPJ);
  end else
  begin
    DM.TBClientesCLI_TIPOPESSOA.Value:='J';
    DM.TBClientesCLI_CNPJ.Value:=FormatarCPFCNPJ(X.CNPJ);
  end;
  DM.TBClientesCLI_BAIRRO.Value:=Copy(NFe.Emit.EnderEmit.xBairro,1,DM.TBClientesCLI_BAIRRO.Size);
  DM.TBClientesCLI_CEP.Value:=FormatarCEP(IntToStr(NFe.Emit.EnderEmit.CEP));
  DM.TBClientesCLI_CIDADE.Value:=Copy(NFe.Emit.EnderEmit.xMun,1,DM.TBClientesCLI_CIDADE.Size);
  DM.TBClientesCLI_CIDADECODIGO.Value:=NFe.Emit.EnderEmit.cMun;
  DM.TBClientesCLI_COMPLEMENTO.Value:=Copy(NFe.Emit.EnderEmit.xCpl,1,DM.TBClientesCLI_COMPLEMENTO.Size);
  DM.TBClientesCLI_ENDERECO.Value:=Copy(NFe.Emit.EnderEmit.xLgr,1,DM.TBClientesCLI_ENDERECO.Size);
  DM.TBClientesCLI_ESTADO.Value:=NFe.Emit.EnderEmit.UF;
  DM.TBClientesCLI_ESTADOCODIGO.Value:=NFe.Emit.EnderEmit.cMun div 100000; //os 2 primeiros digitos do codigo IBGE da cidade.
  DM.TBClientesCLI_IE.Value:=X.IE;
  DM.TBClientesCLI_IM.Value:=StrToIntDef(Digitos(NFe.Emit.IM),0);
  DM.TBClientesCLI_NOME.Value:=Copy(X.Nome,1,DM.TBClientesCLI_NOME.Size);
  DM.TBClientesCLI_NUMERO.Value:=Copy(NFe.Emit.EnderEmit.nro,1,DM.TBClientesCLI_NUMERO.Size);
  DM.TBClientesCLI_PAIS.Value:=NFe.Emit.EnderEmit.xPais;
  DM.TBClientesCLI_PAISCODIGO.Value:=NFe.Emit.EnderEmit.cPais;
  {$ENDREGION}
  DM.TBClientesCLI_DTCADASTRO.Value:=Date;
  DM.TBClientesCLI_HRCADASTRO.Value:=Time;
  DM.TBClientesCLI_DTATUALIZACAO.Value:=Date;
  DM.TBClientesCLI_HRATUALIZACAO.Value:=Time;
  DM.TBClientesCLI_USUARIO.Value:=Apelido;
  DM.TBClientes.Post;
  Codigo:=DM.TBClientesCLI_CODIGO.Value;
  Nome:=DM.TBClientesCLI_NOME.Value;
  DM.TBClientes.Close;
  X.Mensagens:=X.Mensagens+['O emitente deste XML foi cadastrado como Cliente ('+Codigo.ToString+').'];
end;

function LerXMLProdutos(DM: TDMFirenet; Req: THorseRequest; Cadastrar: Boolean; out Cliente: Integer; out ClienteNome: String): TXMLVenda;
//le o XML do FormData; com Cadastrar, cadastra o cliente, o fornecedor e as unidades que faltam (AbrirXML1Click).
var
  ACBr: TACBrNFe;
  NFe: TNFe;
  I: Integer;
begin
  Result:=Default(TXMLVenda);
  Cliente:=0;
  ClienteNome:='';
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

    //emitente no cadastro de clientes (pelo CNPJ ou pelo nome, como no Firenet).
    DM.Query1.Close;
    DM.Query1.SQL.Text:='select first 1 CLI_CODIGO, CLI_NOME from CLIENTES where CLI_CNPJ=:cnpj or CLI_CPF=:cnpj or CLI_NOME=:nome';
    DM.Query1.ParamByName('cnpj').AsString:=FormatarCPFCNPJ(Result.CNPJ);
    DM.Query1.ParamByName('nome').AsString:=Copy(Result.Nome,1,100);
    DM.Query1.Open;
    Cliente:=DM.Query1.FieldByName('CLI_CODIGO').AsInteger;
    ClienteNome:=DM.Query1.FieldByName('CLI_NOME').AsString;
    DM.Query1.Close;
    if (Cliente=0) and Cadastrar then
    CadastrarCliente(DM,Req,NFe,Result,Cliente,ClienteNome);

    //emitente no cadastro de fornecedores: os produtos se referenciam ao fornecedor (PRODUTOSCODIGOS).
    Result.Fornecedor:=LocalizarFornecedor(DM,Result.CNPJ,Result.FornecedorNome);
    if Result.Fornecedor=0 then
    begin
      DM.Query1.Close;
      DM.Query1.SQL.Text:='select first 1 FOR_CODIGO, FOR_NOME from FORNECEDORES where FOR_NOME=:nome';
      DM.Query1.ParamByName('nome').AsString:=Copy(Result.Nome,1,100);
      DM.Query1.Open;
      Result.Fornecedor:=DM.Query1.FieldByName('FOR_CODIGO').AsInteger;
      Result.FornecedorNome:=DM.Query1.FieldByName('FOR_NOME').AsString;
      DM.Query1.Close;
    end;
    if (Result.Fornecedor=0) and Cadastrar then
    CadastrarFornecedor(DM,Req,NFe,Result);

    SetLength(Result.Itens,NFe.Det.Count);
    for I:=0 to NFe.Det.Count-1 do
    begin
      Result.Itens[I]:=LerItem(NFe,I);
      Result.Itens[I].Nome:=UpperCase(Result.Itens[I].Nome);
      if Cadastrar then CadastrarUnidade(DM,Req,Result.Itens[I].Unidade,Result);
    end;
  finally
    ACBr.Free;
  end;
  if Result.Fornecedor=0 then
  raise Exception.Create('O emitente do XML não está cadastrado como fornecedor.');
  for I:=0 to High(Result.Itens) do
  Result.Itens[I].CodigoLocal:=ProdutoDoFornecedor(DM,Result.Fornecedor,Result.Itens[I].Codigo);
end;

function Resposta(DM: TDMFirenet; const X: TXMLVenda; Cliente: Integer; const ClienteNome: String): TJSONObject;
//emitente, cliente, fornecedor, mensagens e os itens: produto local e familia/grupo/marca (do produto ou dos parametros).
var
  Dados, Item: TJSONObject;
  Itens, Mensagens: TJSONArray;
  I: TItemXML;
  S: String;
  PadFam, PadGru, PadMar: Integer;
  PadFamDesc, PadGruDesc, PadMarDesc: String;
begin
  DM.Query1.Close;
  DM.Query1.SQL.Text:='select PAR_PROFAMILIA, FAM_DESCRICAO, PAR_PROGRUPO, GRU_DESCRICAO, PAR_PROMARCA, MAR_DESCRICAO from PARAMETROS '+
    'left join FAMILIAS on PAR_PROFAMILIA=FAM_CODIGO left join GRUPOS on PAR_PROGRUPO=GRU_CODIGO left join MARCAS on PAR_PROMARCA=MAR_CODIGO '+
    'where PAR_CODIGO=1';
  DM.Query1.Open;
  PadFam:=DM.Query1.FieldByName('PAR_PROFAMILIA').AsInteger; PadFamDesc:=DM.Query1.FieldByName('FAM_DESCRICAO').AsString;
  PadGru:=DM.Query1.FieldByName('PAR_PROGRUPO').AsInteger;   PadGruDesc:=DM.Query1.FieldByName('GRU_DESCRICAO').AsString;
  PadMar:=DM.Query1.FieldByName('PAR_PROMARCA').AsInteger;   PadMarDesc:=DM.Query1.FieldByName('MAR_DESCRICAO').AsString;
  DM.Query1.Close;

  Dados:=TJSONObject.Create;
  Dados.AddPair('EMITENTE',X.Nome);
  Dados.AddPair('CNPJ',FormatarCPFCNPJ(X.CNPJ));
  Dados.AddPair('IE',X.IE);
  Dados.AddPair('CLIENTE',TJSONNumber.Create(Cliente));
  Dados.AddPair('CLI_NOME',ClienteNome);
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
    Item.AddPair('CODIGOBARRAS',I.CodigoBarras);
    Item.AddPair('CLASSFISCAL',I.ClassFiscal);
    Item.AddPair('CEST',I.Cest);
    Item.AddPair('VALORUNIT',TJSONNumber.Create(I.ValorUnit));
    Item.AddPair('CODIGOLOCAL',TJSONNumber.Create(I.CodigoLocal));
    if I.CodigoLocal>0 then
    begin
      DM.Query1.Close;
      DM.Query1.SQL.Text:='select PRO_NOME, PRO_FAMILIA, FAM_DESCRICAO, PRO_GRUPO, GRU_DESCRICAO, PRO_MARCA, MAR_DESCRICAO from PRODUTOS '+
        'left join FAMILIAS on PRO_FAMILIA=FAM_CODIGO left join GRUPOS on PRO_GRUPO=GRU_CODIGO left join MARCAS on PRO_MARCA=MAR_CODIGO '+
        'where PRO_CODIGO=:codigo';
      DM.Query1.ParamByName('codigo').AsInteger:=I.CodigoLocal;
      DM.Query1.Open;
      Item.AddPair('PRO_NOME',DM.Query1.FieldByName('PRO_NOME').AsString);
      Item.AddPair('FAMILIA',TJSONNumber.Create(DM.Query1.FieldByName('PRO_FAMILIA').AsInteger));
      Item.AddPair('FAM_DESCRICAO',DM.Query1.FieldByName('FAM_DESCRICAO').AsString);
      Item.AddPair('GRUPO',TJSONNumber.Create(DM.Query1.FieldByName('PRO_GRUPO').AsInteger));
      Item.AddPair('GRU_DESCRICAO',DM.Query1.FieldByName('GRU_DESCRICAO').AsString);
      Item.AddPair('MARCA',TJSONNumber.Create(DM.Query1.FieldByName('PRO_MARCA').AsInteger));
      Item.AddPair('MAR_DESCRICAO',DM.Query1.FieldByName('MAR_DESCRICAO').AsString);
      DM.Query1.Close;
    end else
    begin
      Item.AddPair('PRO_NOME','');
      Item.AddPair('FAMILIA',TJSONNumber.Create(PadFam));
      Item.AddPair('FAM_DESCRICAO',PadFamDesc);
      Item.AddPair('GRUPO',TJSONNumber.Create(PadGru));
      Item.AddPair('GRU_DESCRICAO',PadGruDesc);
      Item.AddPair('MARCA',TJSONNumber.Create(PadMar));
      Item.AddPair('MAR_DESCRICAO',PadMarDesc);
    end;
    Itens.AddElement(Item);
  end;
  Dados.AddPair('ITENS',Itens);
  Result:=TJSONObject.Create;
  Result.AddPair('erro','N');
  Result.AddPair('msg',Dados);
end;

function IndiceDaSequencia(const X: TXMLVenda; Sequencia: Integer): Integer;
var I: Integer;
begin
  for I:=0 to High(X.Itens) do
    if X.Itens[I].Sequencia=Sequencia then Exit(I);
  raise Exception.Create('Item '+Sequencia.ToString+' não encontrado no XML.');
end;

function LerAjustes(Req: THorseRequest): TDictionary<Integer,TAjusteItem>;
//ITENS: [{SEQUENCIA, NOME, FAMILIA, GRUPO, MARCA}] com o que o usuario mudou na tela antes de cadastrar.
var
  Valor: TJSONValue;
  Lista: TJSONArray;
  i: Integer;
  A: TAjusteItem;
begin
  Result:=TDictionary<Integer,TAjusteItem>.Create;
  Valor:=TJSONObject.ParseJSONValue(Req.ContentFields.Field('ITENS').AsString);
  try
    if not (Valor is TJSONArray) then Exit;
    Lista:=TJSONArray(Valor);
    for i:=0 to Lista.Count-1 do
    begin
      A.Nome:=UpperCase(Copy(Trim(San(Lista.Items[i].GetValue<String>('NOME',''))),1,100));
      A.Familia:=Lista.Items[i].GetValue<Integer>('FAMILIA',0);
      A.Grupo:=Lista.Items[i].GetValue<Integer>('GRUPO',0);
      A.Marca:=Lista.Items[i].GetValue<Integer>('MARCA',0);
      Result.AddOrSetValue(Lista.Items[i].GetValue<Integer>('SEQUENCIA',0),A);
    end;
  finally
    Valor.Free;
  end;
end;

function AlterarProduto(DM: TDMFirenet; Req: THorseRequest): String;
//importaralterar: o item ja tem produto local; a mudanca vai direto para o cadastro (AlterarFamilia1Click e os outros).
var
  PRO_CODIGO: Integer;
  Nome: String;
begin
  PRO_CODIGO:=SoNumeros(Req.ContentFields.Field('PRO_CODIGO').AsString);
  if PRO_CODIGO=0 then raise Exception.Create('Nenhum produto selecionado.');
  DM.TBProdutos.Close;
  DM.TBProdutos.ParamByName('codigo').AsInteger:=PRO_CODIGO;
  DM.TBProdutos.Open;
  if DM.TBProdutos.IsEmpty then raise Exception.Create('Produto não encontrado.');
  DM.TBProdutos.Edit;
  try
    if Req.ContentFields.ContainsKey('PRO_NOME') then
    begin
      Nome:=UpperCase(Copy(Trim(San(Req.ContentFields.Field('PRO_NOME').AsString)),1,100));
      if Nome='' then raise Exception.Create('Descrição inválida.');
      DM.TBProdutosPRO_NOME.Value:=Nome;
    end;
    if SoNumeros(Req.ContentFields.Field('PRO_FAMILIA').AsString)<>0 then DM.TBProdutosPRO_FAMILIA.Value:=SoNumeros(Req.ContentFields.Field('PRO_FAMILIA').AsString);
    if SoNumeros(Req.ContentFields.Field('PRO_GRUPO').AsString)<>0 then DM.TBProdutosPRO_GRUPO.Value:=SoNumeros(Req.ContentFields.Field('PRO_GRUPO').AsString);
    if SoNumeros(Req.ContentFields.Field('PRO_MARCA').AsString)<>0 then DM.TBProdutosPRO_MARCA.Value:=SoNumeros(Req.ContentFields.Field('PRO_MARCA').AsString);
    DM.TBProdutosPRO_DTATUALIZACAO.Value:=Date;
    DM.TBProdutosPRO_HRATUALIZACAO.Value:=Time;
    DM.TBProdutosPRO_USUARIO.Value:=ApelidoUsuario(Req);
    DM.TBProdutos.Post;
  except
    DM.TBProdutos.Cancel;
    raise;
  end;
  DM.TBProdutos.Close;
  Result:='Produto '+PRO_CODIGO.ToString+' alterado.';
end;

function ImportarProdutos(DM: TDMFirenet; Req: THorseRequest; const Operacao: String): TJSONObject;
var
  X: TXMLVenda;
  Cliente, Indice, Produto, Cadastrados, I: Integer;
  ClienteNome: String;
  Ajustes: TDictionary<Integer,TAjusteItem>;
  Ajuste: TAjusteItem;
  Opcoes: TOpcoesProdutoXML;
  Item: TItemXML;
  Todos: Boolean;
begin
  Ajustes:=nil;
  try
    try
      FormMain.Logar(PrefixLog+'('+Operacao+') por '+ApelidoUsuario(Req));
      DM.AbrirEmpresaParametros;

      if Operacao='importarabrir' then
      begin
        X:=LerXMLProdutos(DM,Req,True,Cliente,ClienteNome);
        Result:=Resposta(DM,X,Cliente,ClienteNome);
      end else

      if Operacao='importarassociar' then
      begin
        X:=LerXMLProdutos(DM,Req,False,Cliente,ClienteNome);
        Indice:=IndiceDaSequencia(X,SoNumeros(Req.ContentFields.Field('SEQUENCIA').AsString));
        Produto:=SoNumeros(Req.ContentFields.Field('PRO_CODIGO').AsString);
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
        X.Itens[Indice].CodigoLocal:=Produto;
        Result:=Resposta(DM,X,Cliente,ClienteNome);
      end else

      if Operacao='importarcadastrar' then
      begin
        X:=LerXMLProdutos(DM,Req,False,Cliente,ClienteNome);
        Ajustes:=LerAjustes(Req);
        Todos:=UpperCase(Req.ContentFields.Field('TODOS').AsString)='S';
        Indice:=-1;
        if not Todos then
        begin
          Indice:=IndiceDaSequencia(X,SoNumeros(Req.ContentFields.Field('SEQUENCIA').AsString));
          if X.Itens[Indice].CodigoLocal>0 then
          raise Exception.Create('Este produto já está cadastrado e tem o código '+X.Itens[Indice].CodigoLocal.ToString+'.');
        end;
        Cadastrados:=0;
        for I:=0 to High(X.Itens) do
        begin
          if (not Todos) and (I<>Indice) then Continue;
          //de novo pelo codigo do fornecedor: o XML pode ter o mesmo produto em mais de um item.
          X.Itens[I].CodigoLocal:=ProdutoDoFornecedor(DM,X.Fornecedor,X.Itens[I].Codigo);
          if X.Itens[I].CodigoLocal>0 then Continue;
          Item:=X.Itens[I];
          Opcoes:=Default(TOpcoesProdutoXML);
          Opcoes.Fornecedor:=X.Fornecedor;
          Opcoes.UnidadeDoXML:=True;
          if Ajustes.TryGetValue(Item.Sequencia,Ajuste) then
          begin
            if Ajuste.Nome<>'' then Item.Nome:=Ajuste.Nome;
            Opcoes.Familia:=Ajuste.Familia;
            Opcoes.Grupo:=Ajuste.Grupo;
            Opcoes.Marca:=Ajuste.Marca;
          end;
          Produto:=CadastrarProduto(DM,Req,Item,Opcoes);
          AssociarCodigo(DM,Req,X.Fornecedor,Produto,Item.Codigo);
          X.Itens[I].CodigoLocal:=Produto;
          Inc(Cadastrados);
        end;
        X.Mensagens:=X.Mensagens+[Cadastrados.ToString+' produto(s) cadastrado(s).'];
        Result:=Resposta(DM,X,Cliente,ClienteNome);
      end else

      if Operacao='importaralterar' then
      begin
        Result:=TJSONObject.Create;
        Result.AddPair('erro','N');
        Result.AddPair('msg',AlterarProduto(DM,Req));
      end else

      raise Exception.Create('Operação inválida: '+Operacao);

    except on ex:Exception do
      begin
        FormMain.Logar(PrefixLog+'('+Operacao+') exception: '+ex.Message);
        Result:=RetornoErro(ex.Message);
      end;
    end;
  finally
    Ajustes.Free;
  end;
end;

end.
