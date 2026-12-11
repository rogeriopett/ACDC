//Atualizacoes:
//2026.11.29 - Controle de acessos: funcoes registradas no RegistrarRotas (RegistrarFuncao); listar e localizar ficam livres.
//2026.11.30 - Libera o objeto do GetUserFromToken no fim das funcoes que o usam (vazava memoria a cada chamada).
//2026.12.08 - Relatorios do ProdutosRel do Firenet: ops rel01..rel24 (unit ProdutosRelatorio), cada uma registrada no controle de acessos.
//2026.12.08 - Fotos do produto (FormProdutosFotos do Firenet, unit ProdutosFotos): fotos e foto livres; inserirfoto, excluirfoto,
//             fotoprincipal e descricaofoto registradas.
//2026.12.08 - Codigos do produto nos fornecedores (FormProdutosCodigos do Firenet, unit ProdutosCodigos): codigos livre; inserircodigo,
//             atualizarcodigo e excluircodigo registradas.
//2026.12.08 - Listar: filtro PRO_STATUS (A ativos, I inativos, vazio todos).
//2026.12.08 - Markup do produto (PRO_MARKUPCODIGO): o indice vem do cadastro (MKP_MARKUP), nao da tela. No atualizar, markup trocado com
//             o PAR_USARMARKUP='S' refaz os precos como o CalcularPrecos do FormProdutosPrecos do Firenet (AplicarMarkup).
//2026.12.08 - Listar: filtros GRU_DESCRICAO e FAM_DESCRICAO (comeca com), por parametro; left join FAMILIAS para o filtro da familia.
//2026.12.08 - Listar: filtro do codigo por parametro (entrava no SQL sem tratamento: SQL injection); texto que nao e numero inteiro so
//             procura nos codigos de barras e de fabrica.
//2026.12.08 - Reforma tributaria: o PRO_REGRAFISCAL vem da tela no inserir (vazio = PAR_REGRAFISCALPADRAO, como no AfterInsert do
//             Firenet; antes gravava 1 fixo) e no atualizar (antes nao gravava); op regrafiscal (livre) com os campos da regra para a aba
//             Reforma Tributaria (LocRegrasFiscaisExit do Firenet); parametros devolve o PAR_REGRAFISCALPADRAO.
//2026.12.08 - Duplicar: copia a regra fiscal do produto de origem (gravava 1 fixo).
//2026.12.08 - Menu Atualizar do FormProdutos do Firenet (unit ProdutosAtualizar): ops atz*, todas registradas. Parametros devolve tambem
//             o PAR_ALMOXARIFADOPADRAO (com o ALM_DESCRICAO) e o PAR_USARMARKUP.
//2026.12.08 - op gtin (unit ProdutosGTIN): consulta do codigo de barras na SEFAZ (FormProdutosGTIN do Firenet), registrada.
//2026.12.08 - Importar produtos de XML (FormProdutosImportar, unit ProdutosImportarXML): ops importar*, registradas.
//2026.12.08 - Exportar a tabela de produtos em CSV/XLS (FormProdutosExportar, unit ProdutosExportar): op exportar, registrada.
//2026.12.08 - Menu Composicao (FormProdutosComp/FormProdutosCompTree, unit ProdutosComposicao): ops composicao*, compostotransformar e simplestransformar.
//2026.12.09 - Modalidade e modalidade ST do ICMS gravadas com Trim, sem o San: ele tirava os parenteses ("0 - MARGEM VALOR AGREGADO (%)"
//             virava "... %") e o valor nao batia com as opcoes do Angus, que mostrava o campo vazio.
unit Firenet.Produtos;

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
function Estoque(DM: TDMFirenet; Req: THorseRequest): TJSONObject;
function Parametros(DM: TDMFirenet; Req: THorseRequest): TJSONObject;
function Duplicar(DM: TDMFirenet; Req: THorseRequest): TJSONObject;
function RegraFiscal(DM: TDMFirenet; Req: THorseRequest): TJSONObject;
function CriarAlmoxarifados(DM: TDMFirenet; Produto: Integer): Boolean;

const
  PrefixLog='FIRENET.PRODUTOS: ';
  Campos='PRO_ALIQCOFINS, PRO_ALIQCOFINSST, PRO_ALIQICMS, PRO_ALIQICMSADICST, PRO_ALIQICMSRED, PRO_ALIQICMSST, '+
    'PRO_ALIQIPI, PRO_ALIQPIS, PRO_ALIQPISST, PRO_CEST, PRO_CFOP, PRO_CFOPFORA, PRO_CLASSFISCAL, PRO_CODIGO, PRO_CODIGOBARRAS, PRO_CODIGOFAB, PRO_COMISSAO, PRO_COMPOEBASEICMS, '+
    'PRO_COMPOEBASEICMSST, PRO_COMPOSTO, PRO_CONVERSAO, PRO_CSTCOFINS, PRO_CSTICMS, PRO_CSTIPI, PRO_CSTPIS, PRO_DESCMAX, PRO_ENQUADRAMENTOIPI, PRO_ESTOQUEATUAL, PRO_EXCECAO, PRO_FCI, '+
    'PRO_INCENTIVOISS, PRO_INDICADORISS, PRO_LOCALIZACAO, PRO_MODICMS, PRO_MODICMSST, PRO_NOME, PRO_OBSERVACOES, PRO_ORIGEM, PRO_PESO, PRO_PRECOCUSTO, PRO_PRECOVENDA, PRO_PRECO1, '+
    'PRO_PRECO2, PRO_PRECO3, PRO_PRECO4, PRO_PRECO5, PRO_PRECO6, PRO_STATUS, PRO_TIPO, PRO_TIPOISS, PRO_UNIDADE, CLF_DESCRICAO, CLF_EXCECAO, GRU_DESCRICAO, ICM_DESCRICAO, IPI_DESCRICAO, '+
    'ISS_DESCRICAO, PIS.PIS_DESCRICAO as PIS_DESCRICAO, COFINS.PIS_DESCRICAO as PIS_DESCRICAO1';

implementation
uses Acessos, Funcoes, ProdutosRelatorio, ProdutosFotos, ProdutosCodigos, ProdutosAtualizar, ProdutosGTIN, ProdutosImportarXML, ProdutosExportar, ProdutosComposicao;

procedure AplicarMarkup(DM: TDMFirenet; Codigo: Integer; Recalcular: Boolean); forward;
function LerRegraFiscal(DM: TDMFirenet; Req: THorseRequest; Padrao: Integer): Integer; forward;

procedure RegistrarRotas;
begin
  THorse.AddCallback(FormMain.Privado()).Post('/firenet/produtos', VerificarOperacao);
  //controle de acessos (Acessos.pas). Livres: listar, localizar e as leituras usadas por outras telas.
  RegistrarFuncao('firenet/produtos','visualizar','Produtos','Visualizar');
  RegistrarFuncao('firenet/produtos','atualizar', 'Produtos','Editar');
  RegistrarFuncao('firenet/produtos','inserir',   'Produtos','Incluir');
  RegistrarFuncao('firenet/produtos','excluir',   'Produtos','Excluir');
  RegistrarFuncao('firenet/produtos','duplicar',  'Produtos','Duplicar');
  RegistrarFuncao('firenet/produtos','inserirfoto',  'Produtos','Fotos: incluir');
  RegistrarFuncao('firenet/produtos','excluirfoto',  'Produtos','Fotos: excluir');
  RegistrarFuncao('firenet/produtos','fotoprincipal','Produtos','Fotos: definir a principal');
  RegistrarFuncao('firenet/produtos','descricaofoto','Produtos','Fotos: alterar a descrição');
  RegistrarFuncao('firenet/produtos','inserircodigo',  'Produtos','Códigos nos fornecedores: incluir');
  RegistrarFuncao('firenet/produtos','atualizarcodigo','Produtos','Códigos nos fornecedores: editar');
  RegistrarFuncao('firenet/produtos','excluircodigo',  'Produtos','Códigos nos fornecedores: excluir');
  RegistrarFuncao('firenet/produtos','gtin','Produtos','Consultar código de barras (GTIN)');
  RegistrarFuncao('firenet/produtos','importarabrir',    'Produtos','Importar XML: abrir (cadastra cliente, fornecedor e unidades)');
  RegistrarFuncao('firenet/produtos','importarassociar', 'Produtos','Importar XML: informar o produto local');
  RegistrarFuncao('firenet/produtos','importarcadastrar','Produtos','Importar XML: cadastrar produtos');
  RegistrarFuncao('firenet/produtos','importaralterar',  'Produtos','Importar XML: alterar produto cadastrado');
  RegistrarFuncao('firenet/produtos','exportar','Produtos','Exportar tabela de produtos (CSV/XLS)');
  RegistrarFuncao('firenet/produtos','compostotransformar',   'Produtos','Composição: transformar em produto composto');
  RegistrarFuncao('firenet/produtos','simplestransformar',    'Produtos','Composição: transformar em produto simples');
  RegistrarFuncao('firenet/produtos','composicaoinserir',     'Produtos','Composição: incluir item');
  RegistrarFuncao('firenet/produtos','composicaoatualizar',   'Produtos','Composição: alterar item');
  RegistrarFuncao('firenet/produtos','composicaoexcluir',     'Produtos','Composição: excluir item');
  RegistrarFuncao('firenet/produtos','composicaoordenar',     'Produtos','Composição: sugerir ordenação');
  RegistrarFuncao('firenet/produtos','composicaocusto',       'Produtos','Composição: atualizar custo da composição');
  RegistrarFuncao('firenet/produtos','composicaoaplicarcusto','Produtos','Composição: preço de custo pelo custo da composição');
  RegistrarFuncao('firenet/produtos','composicaobaixar',      'Produtos','Composição: alterar campo Baixar');
  RegistrarFuncao('firenet/produtos','atzcustocompostos','Produtos','Atualizar: custo composição dos produtos compostos');
  RegistrarFuncao('firenet/produtos','atzdescmax','Produtos','Atualizar: desconto máximo');
  RegistrarFuncao('firenet/produtos','atzcustocomposicao','Produtos','Atualizar: preço de custo com o custo composição');
  RegistrarFuncao('firenet/produtos','atzminmax','Produtos','Atualizar: estoque mínimo e máximo');
  RegistrarFuncao('firenet/produtos','atzestoquesoma','Produtos','Atualizar: estoque atual com a soma dos almoxarifados');
  RegistrarFuncao('firenet/produtos','atzprecovenda','Produtos','Atualizar: preço de venda');
  RegistrarFuncao('firenet/produtos','atzreajuste','Produtos','Atualizar: preço de venda - reajuste');
  RegistrarFuncao('firenet/produtos','atztabelaproduto','Produtos','Atualizar: tabela de preços do produto');
  RegistrarFuncao('firenet/produtos','atzoutroscampos','Produtos','Atualizar: outros campos');
  RegistrarFuncao('firenet/produtos','atzrecalcmargem','Produtos','Atualizar: recalcular campo margem');
  RegistrarFuncao('firenet/produtos','atztabelaprecos','Produtos','Atualizar: tabela de preços de todos os produtos');
  RegistrarFuncao('firenet/produtos','rel01','Produtos','Relatório: Ficha técnica');
  RegistrarFuncao('firenet/produtos','rel02','Produtos','Relatório: Tabela de preços');
  RegistrarFuncao('firenet/produtos','rel03','Produtos','Relatório: Tabela de preços sem agrupamento');
  RegistrarFuncao('firenet/produtos','rel04','Produtos','Relatório: Produtos');
  RegistrarFuncao('firenet/produtos','rel05','Produtos','Relatório: Produtos com quantidade abaixo do estoque mínimo');
  RegistrarFuncao('firenet/produtos','rel06','Produtos','Relatório: Produtos com quantidade acima do estoque máximo');
  RegistrarFuncao('firenet/produtos','rel07','Produtos','Relatório: Produtos com quantidade abaixo do estoque máximo');
  RegistrarFuncao('firenet/produtos','rel08','Produtos','Relatório: Produtos com quantidade negativa');
  RegistrarFuncao('firenet/produtos','rel09','Produtos','Relatório: Produtos com quantidade negativa ou zerada');
  RegistrarFuncao('firenet/produtos','rel10','Produtos','Relatório: Produtos com quantidade diferente de zero');
  RegistrarFuncao('firenet/produtos','rel11','Produtos','Relatório: Produtos com quantidade diferente do total dos almoxarifados');
  RegistrarFuncao('firenet/produtos','rel12','Produtos','Relatório: Produtos com preço de custo zerado ou negativo');
  RegistrarFuncao('firenet/produtos','rel13','Produtos','Relatório: Produtos com código de fornecedores');
  RegistrarFuncao('firenet/produtos','rel14','Produtos','Relatório: Produtos compostos sintético');
  RegistrarFuncao('firenet/produtos','rel15','Produtos','Relatório: Produtos compostos analítico');
  RegistrarFuncao('firenet/produtos','rel16','Produtos','Relatório: Produtos compostos com preço de custo menor que o da composição');
  RegistrarFuncao('firenet/produtos','rel17','Produtos','Relatório: Produtos compostos de um produto');
  RegistrarFuncao('firenet/produtos','rel18','Produtos','Relatório: Produtos por grupo sem foto');
  RegistrarFuncao('firenet/produtos','rel19','Produtos','Relatório: Produtos por unidade de medida');
  RegistrarFuncao('firenet/produtos','rel20','Produtos','Relatório: Produtos vs produtos reais');
  RegistrarFuncao('firenet/produtos','rel21','Produtos','Relatório: Posição atual do estoque');
  RegistrarFuncao('firenet/produtos','rel22','Produtos','Relatório: Posição atual do estoque - sem valores');
  RegistrarFuncao('firenet/produtos','rel23','Produtos','Relatório: Posição atual do estoque por almoxarifado');
  RegistrarFuncao('firenet/produtos','rel24','Produtos','Relatório: Posição atual do estoque por almoxarifado - sem valores');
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

      if ProdutosRelatorio.NumeroRelatorio(Operacao)>0 then Res.Send( ProdutosRelatorio.Relatorio(DM,Req,ProdutosRelatorio.NumeroRelatorio(Operacao)) ).Status(200) else
      if Operacao='listar'     then Res.Send( Listar(DM,Req)     ).Status(200) else
      if Operacao='visualizar' then Res.Send( Visualizar(DM,Req) ).Status(200) else
      if Operacao='atualizar'  then Res.Send( Atualizar(DM,Req)  ).Status(200) else
      if Operacao='inserir'    then Res.Send( Inserir(DM,Req)    ).Status(200) else
      if Operacao='excluir'    then Res.Send( Excluir(DM,Req)    ).Status(200) else
      if Operacao='localizar'  then Res.Send( Localizar(DM,Req)  ).Status(200) else
      if Operacao='estoque'    then Res.Send( Estoque(DM,Req)    ).Status(200) else
      if Operacao='parametros' then Res.Send( Parametros(DM,Req) ).Status(200) else
      if Operacao='duplicar'   then Res.Send( Duplicar(DM,Req)   ).Status(200) else
      if Operacao='regrafiscal' then Res.Send( RegraFiscal(DM,Req) ).Status(200) else
      if Operacao='fotos'         then Res.Send( ProdutosFotos.Fotos(DM,Req)         ).Status(200) else
      if Operacao='foto'          then Res.Send( ProdutosFotos.Foto(DM,Req)          ).Status(200) else
      if Operacao='inserirfoto'   then Res.Send( ProdutosFotos.InserirFoto(DM,Req)   ).Status(200) else
      if Operacao='excluirfoto'   then Res.Send( ProdutosFotos.ExcluirFoto(DM,Req)   ).Status(200) else
      if Operacao='fotoprincipal' then Res.Send( ProdutosFotos.FotoPrincipal(DM,Req) ).Status(200) else
      if Operacao='descricaofoto' then Res.Send( ProdutosFotos.DescricaoFoto(DM,Req) ).Status(200) else
      if Operacao='codigos'         then Res.Send( ProdutosCodigos.Codigos(DM,Req)         ).Status(200) else
      if Operacao='inserircodigo'   then Res.Send( ProdutosCodigos.InserirCodigo(DM,Req)   ).Status(200) else
      if Operacao='atualizarcodigo' then Res.Send( ProdutosCodigos.AtualizarCodigo(DM,Req) ).Status(200) else
      if Operacao='excluircodigo'   then Res.Send( ProdutosCodigos.ExcluirCodigo(DM,Req)   ).Status(200) else
      if Operacao='gtin'            then Res.Send( ProdutosGTIN.ConsultarGTIN(DM,Req)      ).Status(200) else
      if (Operacao='importarabrir') or (Operacao='importarassociar') or (Operacao='importarcadastrar') or (Operacao='importaralterar') then
      Res.Send( ProdutosImportarXML.ImportarProdutos(DM,Req,Operacao) ).Status(200) else
      if Operacao='exportar'        then Res.Send( ProdutosExportar.Exportar(DM,Req)        ).Status(200) else
      if (Operacao='compostotransformar') or (Operacao='simplestransformar') or Operacao.StartsWith('composicao') then
      Res.Send( ProdutosComposicao.Composicao(DM,Req,Operacao) ).Status(200) else
      if Operacao='atzcustocompostos' then Res.Send( ProdutosAtualizar.AtzCustoCompostos(DM,Req) ).Status(200) else
      if Operacao='atzdescmax' then Res.Send( ProdutosAtualizar.AtzDescMax(DM,Req) ).Status(200) else
      if Operacao='atzcustocomposicao' then Res.Send( ProdutosAtualizar.AtzCustoComposicao(DM,Req) ).Status(200) else
      if Operacao='atzminmax' then Res.Send( ProdutosAtualizar.AtzMinMax(DM,Req) ).Status(200) else
      if Operacao='atzestoquesoma' then Res.Send( ProdutosAtualizar.AtzEstoqueSoma(DM,Req) ).Status(200) else
      if Operacao='atzprecovenda' then Res.Send( ProdutosAtualizar.AtzPrecoVenda(DM,Req) ).Status(200) else
      if Operacao='atzreajuste' then Res.Send( ProdutosAtualizar.AtzReajuste(DM,Req) ).Status(200) else
      if Operacao='atztabelaproduto' then Res.Send( ProdutosAtualizar.AtzTabelaProduto(DM,Req) ).Status(200) else
      if Operacao='atzoutroscampos' then Res.Send( ProdutosAtualizar.AtzOutrosCampos(DM,Req) ).Status(200) else
      if Operacao='atzrecalcmargem' then Res.Send( ProdutosAtualizar.AtzRecalcMargem(DM,Req) ).Status(200) else
      if Operacao='atztabelaprecos' then Res.Send( ProdutosAtualizar.AtzTabelaPrecos(DM,Req) ).Status(200) else
      begin
        FormMain.Logar(PrefixLog+'sem op.');
        raise Exception.Create('Recurso não encontrado.');
      end;

    except on ex:Exception do
      begin
        FormMain.Logar(PrefixLog+'(op) exception: '+ex.Message);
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
  Where, PRO_CODIGO, PRO_LOCALIZACAO, PRO_NOME, PRO_STATUS, GRU_DESCRICAO, FAM_DESCRICAO: String;
  Listagem: TJSONArray;
  Retorno: TJSONObject;
begin
  try
    Pagina         :=SoNumeros(Req.ContentFields.Field('pagina').AsString);
    PRO_CODIGO     :=Trim(Req.ContentFields.Field('PRO_CODIGO').AsString);
    PRO_LOCALIZACAO:=San(Req.ContentFields.Field('PRO_LOCALIZACAO').AsString);
    PRO_NOME       :=San(Req.ContentFields.Field('PRO_NOME').AsString);
    PRO_STATUS     :=UpperCase(Trim(Req.ContentFields.Field('PRO_STATUS').AsString));
    GRU_DESCRICAO  :=Trim(Req.ContentFields.Field('GRU_DESCRICAO').AsString);
    FAM_DESCRICAO  :=Trim(Req.ContentFields.Field('FAM_DESCRICAO').AsString);
    Where:='';
    if PRO_CODIGO<>''      then Where:=Where+' and (PRO_CODIGO=:codigo or PRO_CODIGOBARRAS like :codigotexto or PRO_CODIGOFAB like :codigotexto)'; //por parametro (abaixo).
    if PRO_NOME<>''        then Where:=Where+' and PRO_NOME like '+QuotedStr(PRO_NOME+'%');
    if PRO_LOCALIZACAO<>'' then Where:=Where+' and PRO_LOCALIZACAO like '+QuotedStr(PRO_LOCALIZACAO+'%');
    if (PRO_STATUS='A') or (PRO_STATUS='I') then Where:=Where+' and PRO_STATUS='+QuotedStr(PRO_STATUS); //vazio = todos.
    if GRU_DESCRICAO<>'' then Where:=Where+' and GRU_DESCRICAO like :grupo'; //por parametro (abaixo).
    if FAM_DESCRICAO<>'' then Where:=Where+' and FAM_DESCRICAO like :familia';

    FormMain.Logar(PrefixLog+'(listar) Pagina: '+Pagina.ToString+', CODIGO: '+PRO_CODIGO+', NOME: '+PRO_NOME+', STATUS: '+PRO_STATUS);

    Registros:=StrToInt(FormMain.Edit2.Text);
    Skip:=Registros * (Pagina - 1);

    DM.Query1.Close;
    DM.Query1.SQL.Clear;
    DM.Query1.SQL.Add('select first('+Registros.ToString+') skip('+Skip.ToString+') '+Campos+' from PRODUTOS '+
      'left join GRUPOS on PRO_GRUPO=GRU_CODIGO '+
      'left join FAMILIAS on PRO_FAMILIA=FAM_CODIGO '+
      'left join CLASSFISCAL on PRO_CLASSFISCAL=CLF_CODIGO and PRO_EXCECAO=CLF_EXCECAO '+
      'left join ICMS on PRO_CSTICMS=ICM_CODIGO '+
      'left join IPI on PRO_CSTIPI=IPI_CODIGO '+
      'left join ISS on PRO_TIPOISS=ISS_CODIGO '+
      'left join PISCOFINS as PIS on PRO_CSTPIS=PIS.PIS_CODIGO '+
      'left join PISCOFINS as COFINS on PRO_CSTCOFINS=COFINS.PIS_CODIGO '+
      'where 1=1 '+Where+' order by PRO_NOME');
    if PRO_CODIGO<>'' then
    begin
      DM.Query1.ParamByName('codigo').AsInteger:=StrToIntDef(PRO_CODIGO,-1); //nao e inteiro (ou e um codigo de barras longo): nao acha pelo codigo.
      DM.Query1.ParamByName('codigotexto').AsString:=PRO_CODIGO+'%';
    end;
    if GRU_DESCRICAO<>'' then DM.Query1.ParamByName('grupo').AsString:=GRU_DESCRICAO+'%';
    if FAM_DESCRICAO<>'' then DM.Query1.ParamByName('familia').AsString:=FAM_DESCRICAO+'%';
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
      FormMain.Logar(PrefixLog+'(listar) exception: '+ex.Message);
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
  PRO_CODIGO: Integer;
begin
  try
    PRO_CODIGO:=SoNumeros(Req.ContentFields.Field('PRO_CODIGO').AsString);

    FormMain.Logar(PrefixLog+'(visualizar) '+PRO_CODIGO.ToString);

    DM.TBProdutos.Close;
    DM.TBProdutos.ParamByName('codigo').AsInteger:=PRO_CODIGO;
    DM.TBProdutos.Open;
    if DM.TBProdutos.IsEmpty then
    raise Exception.Create('Registro não encontrado.');

    Registro:=DM.TBProdutos.ToJSONObject;
    Retorno:=TJSONObject.Create;
    Retorno.AddPair('erro','N');
    Retorno.AddPair('msg',Registro);
    DM.Query1.Close;

    Result:=Retorno;

  except on ex:Exception do
    begin
      FormMain.Logar(PrefixLog+'(visualizar) exception: '+ex.Message);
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
  PRO_NOME, PRO_UNIDADE: String;
  PRO_CODIGO, PRO_FAMILIA, PRO_GRUPO, PRO_MARCA, PRO_FORNECEDOR: Integer;
begin
  Usuario:=nil;
  try
    PRO_CODIGO    :=Req.ContentFields.Field('PRO_CODIGO').AsInteger;
    PRO_NOME      :=San(Req.ContentFields.Field('PRO_NOME').AsString);
    PRO_FAMILIA   :=Req.ContentFields.Field('PRO_FAMILIA').AsInteger;
    PRO_GRUPO     :=Req.ContentFields.Field('PRO_GRUPO').AsInteger;
    PRO_MARCA     :=Req.ContentFields.Field('PRO_MARCA').AsInteger;
    PRO_FORNECEDOR:=Req.ContentFields.Field('PRO_FORNECEDOR').AsInteger;
    PRO_UNIDADE   :=San(Req.ContentFields.Field('PRO_UNIDADE').AsString);

    Obrigatorio(PRO_NOME,'NOME');
    Obrigatorio(PRO_FAMILIA.ToString,'Família','0');
    Obrigatorio(PRO_GRUPO.ToString,'Grupo','0');
    Obrigatorio(PRO_MARCA.ToString,'Marca','0');
    Obrigatorio(PRO_FORNECEDOR.ToString,'Fornecedor','0');
    Obrigatorio(PRO_UNIDADE,'Unidade');

    Usuario:=GetUserFromToken(Req);

    FormMain.Logar(PrefixLog+'(atualizar) '+PRO_CODIGO.ToString);

    DM.TBProdutos.Close;
    DM.TBProdutos.ParamByName('codigo').AsInteger:=PRO_CODIGO;
    DM.TBProdutos.Open;
    if DM.TBProdutos.IsEmpty then
    raise Exception.Create('Registro não encontrado.');

    DM.TBProdutos.Edit;
    {$REGION 'Campos Produtos'}
    DM.TBProdutosPRO_ALIQCOFINS.Value:=Req.ContentFields.Field('PRO_ALIQCOFINS').AsExtended;
    DM.TBProdutosPRO_ALIQCOFINSST.Value:=Req.ContentFields.Field('PRO_ALIQCOFINSST').AsExtended;
    DM.TBProdutosPRO_ALIQICMS.Value:=Req.ContentFields.Field('PRO_ALIQICMS').AsExtended;
    DM.TBProdutosPRO_ALIQICMSADICST.Value:=Req.ContentFields.Field('PRO_ALIQICMSADICST').AsExtended;
    DM.TBProdutosPRO_ALIQICMSRED.Value:=Req.ContentFields.Field('PRO_ALIQICMSRED').AsExtended;
    DM.TBProdutosPRO_ALIQICMSST.Value:=Req.ContentFields.Field('PRO_ALIQICMSST').AsExtended;
    DM.TBProdutosPRO_ALIQIPI.Value:=Req.ContentFields.Field('PRO_ALIQIPI').AsExtended;
    DM.TBProdutosPRO_ALIQISS.Value:=Req.ContentFields.Field('PRO_ALIQISS').AsExtended;
    DM.TBProdutosPRO_ALIQOUTROS.Value:=Req.ContentFields.Field('PRO_ALIQOUTROS').AsExtended;
    DM.TBProdutosPRO_ALIQPIS.Value:=Req.ContentFields.Field('PRO_ALIQPIS').AsExtended;
    DM.TBProdutosPRO_ALIQPISST.Value:=Req.ContentFields.Field('PRO_ALIQPISST').AsExtended;
    DM.TBProdutosPRO_ALTURA.Value:=Req.ContentFields.Field('PRO_ALTURA').AsInteger;
    DM.TBProdutosPRO_ATUALIZAR.Value:='S';
    //DM.TBProdutosPRO_ATUALIZATABELA.Value:='S';
    DM.TBProdutosPRO_CEST.Value:=San(Req.ContentFields.Field('PRO_CEST').AsString);
    DM.TBProdutosPRO_CFOP.Value:=Req.ContentFields.Field('PRO_CFOP').AsInteger;
    DM.TBProdutosPRO_CFOPFORA.Value:=Req.ContentFields.Field('PRO_CFOPFORA').AsInteger;
    DM.TBProdutosPRO_CLASSFISCAL.Value:=San(Req.ContentFields.Field('PRO_CLASSFISCAL').AsString);
    //DM.TBProdutosPRO_CODIGO.Value:=
    DM.TBProdutosPRO_CODIGOBARRAS.Value:=San(Req.ContentFields.Field('PRO_CODIGOBARRAS').AsString);
    DM.TBProdutosPRO_CODIGOFAB.Value:=San(Req.ContentFields.Field('PRO_CODIGOFAB').AsString);
    DM.TBProdutosPRO_COMISSAO.Value:=Req.ContentFields.Field('PRO_COMISSAO').AsExtended;
    DM.TBProdutosPRO_COMPOEBASEICMS.Value:=San(Req.ContentFields.Field('PRO_COMPOEBASEICMS').AsString);
    DM.TBProdutosPRO_COMPOEBASEICMSST.Value:=San(Req.ContentFields.Field('PRO_COMPOEBASEICMSST').AsString);
    DM.TBProdutosPRO_COMPOSTO.Value:='N';
    DM.TBProdutosPRO_CONVERSAO.Value:=Req.ContentFields.Field('PRO_CONVERSAO').AsExtended;
    DM.TBProdutosPRO_CORSABOR.Value:=San(Req.ContentFields.Field('PRO_CORSABOR').AsString);
    DM.TBProdutosPRO_CSTCOFINS.Value:=Req.ContentFields.Field('PRO_CSTCOFINS').AsInteger;
    DM.TBProdutosPRO_CSTICMS.Value:=Req.ContentFields.Field('PRO_CSTICMS').AsInteger;
    DM.TBProdutosPRO_CSTIPI.Value:=Req.ContentFields.Field('PRO_CSTIPI').AsInteger;
    DM.TBProdutosPRO_CSTPIS.Value:=Req.ContentFields.Field('PRO_CSTPIS').AsInteger;
    DM.TBProdutosPRO_CUBICO.Value:=Req.ContentFields.Field('PRO_ALTURA').AsInteger * Req.ContentFields.Field('PRO_LARGURA').AsInteger * Req.ContentFields.Field('PRO_PROFUNDIDADE').AsInteger;
    DM.TBProdutosPRO_DESCMAX.Value:=Req.ContentFields.Field('PRO_DESCMAX').AsExtended;
    DM.TBProdutosPRO_DESCRICAO.Value:=San(Req.ContentFields.Field('PRO_DESCRICAO').AsString,0);
    DM.TBProdutosPRO_DTATUALIZACAO.Value:=Date;
    //DM.TBProdutosPRO_DTCADASTRO.Value:=Date;
    //DM.TBProdutosPRO_DTULTCOMPRA.Value:=
    //DM.TBProdutosPRO_DTULTVENDA.Value:=
    DM.TBProdutosPRO_ENQUADRAMENTOIPI.Value:=Req.ContentFields.Field('PRO_ENQUADRAMENTOIPI').AsInteger;
    //DM.TBProdutosPRO_ESTOQUEATUAL.Value:=0;
    DM.TBProdutosPRO_ESTOQUEMAX.Value:=Req.ContentFields.Field('PRO_ESTOQUEMAX').AsExtended;
    DM.TBProdutosPRO_ESTOQUEMIN.Value:=Req.ContentFields.Field('PRO_ESTOQUEMIN').AsExtended;
    DM.TBProdutosPRO_EXCECAO.Value:=Req.ContentFields.Field('PRO_EXCECAO').AsInteger;
    DM.TBProdutosPRO_FAMILIA.Value:=PRO_FAMILIA;
    DM.TBProdutosPRO_FCI.Value:=San(Req.ContentFields.Field('PRO_FCI').AsString);
    DM.TBProdutosPRO_FORNECEDOR.Value:=PRO_FORNECEDOR;
    DM.TBProdutosPRO_GENERO.Value:=Req.ContentFields.Field('PRO_GENERO').AsInteger;
    DM.TBProdutosPRO_GRUPO.Value:=PRO_GRUPO;
    DM.TBProdutosPRO_HRATUALIZACAO.Value:=Time;
    //DM.TBProdutosPRO_HRCADASTRO.Value:=Time;
    DM.TBProdutosPRO_ICMSALIQUOTAPOR.Value:=San(Req.ContentFields.Field('PRO_ICMSALIQUOTAPOR').AsString);
    DM.TBProdutosPRO_INCENTIVOISS.Value:=San(Req.ContentFields.Field('PRO_INCENTIVOISS').AsString);
    DM.TBProdutosPRO_INDICADORISS.Value:=San(Req.ContentFields.Field('PRO_INDICADORISS').AsString);
    DM.TBProdutosPRO_INTERNET.Value:=San(Req.ContentFields.Field('PRO_INTERNET').AsString);
    DM.TBProdutosPRO_LARGURA.Value:=Req.ContentFields.Field('PRO_LARGURA').AsInteger;
    DM.TBProdutosPRO_LOCALIZACAO.Value:=San(Req.ContentFields.Field('PRO_LOCALIZACAO').AsString);
    DM.TBProdutosPRO_MARCA.Value:=PRO_MARCA;
    //DM.TBProdutosPRO_MARGEM.Value:=DM.TBParametrosPAR_MARGEMPADRAO.Value;
    //DM.TBProdutosPRO_MARGEM1.Value:=DM.TBTabPrecoTAB_MARGEM1.Value;
    //DM.TBProdutosPRO_MARGEM2.Value:=DM.TBTabPrecoTAB_MARGEM2.Value;
    //DM.TBProdutosPRO_MARGEM3.Value:=DM.TBTabPrecoTAB_MARGEM3.Value;
    //DM.TBProdutosPRO_MARGEM4.Value:=DM.TBTabPrecoTAB_MARGEM4.Value;
    //DM.TBProdutosPRO_MARGEM5.Value:=DM.TBTabPrecoTAB_MARGEM5.Value;
    //DM.TBProdutosPRO_MARGEM6.Value:=DM.TBTabPrecoTAB_MARGEM6.Value;
    //markup trocado: indice do cadastro e, com o PAR_USARMARKUP='S', os precos refeitos (AplicarMarkup).
    if SoNumeros(Req.ContentFields.Field('PRO_MARKUPCODIGO').AsString)<>DM.TBProdutosPRO_MARKUPCODIGO.Value then
    AplicarMarkup(DM,SoNumeros(Req.ContentFields.Field('PRO_MARKUPCODIGO').AsString),True);
    DM.TBProdutosPRO_REGRAFISCAL.Value:=LerRegraFiscal(DM,Req,0);
    DM.TBProdutosPRO_MODICMS.Value:=Trim(Req.ContentFields.Field('PRO_MODICMS').AsString);
    DM.TBProdutosPRO_MODICMSST.Value:=Trim(Req.ContentFields.Field('PRO_MODICMSST').AsString);
    DM.TBProdutosPRO_NOME.Value:=PRO_NOME;
    DM.TBProdutosPRO_OBSERVACOES.Value:=San(Req.ContentFields.Field('PRO_OBSERVACOES').AsString,0);
    DM.TBProdutosPRO_OFERTA.Value:=San(Req.ContentFields.Field('PRO_OFERTA').AsString);
    DM.TBProdutosPRO_ORIGEM.Value:=San(Req.ContentFields.Field('PRO_ORIGEM').AsString);
    DM.TBProdutosPRO_PALAVRASCHAVE.Value:=San(Req.ContentFields.Field('PRO_PALAVRASCHAVE').AsString);
    DM.TBProdutosPRO_PESAVEL.Value:=San(Req.ContentFields.Field('PRO_PESAVEL').AsString);
    DM.TBProdutosPRO_PESO.Value:=Req.ContentFields.Field('PRO_PESO').AsExtended;
    //DM.TBProdutosPRO_PRECO1.Value:=0;
    //DM.TBProdutosPRO_PRECO2.Value:=0;
    //DM.TBProdutosPRO_PRECO3.Value:=0;
    //DM.TBProdutosPRO_PRECO4.Value:=0;
    //DM.TBProdutosPRO_PRECO5.Value:=0;
    //DM.TBProdutosPRO_PRECO6.Value:=0;
    //DM.TBProdutosPRO_PRECOCUSTO.Value:=0;
    //DM.TBProdutosPRO_PRECOCUSTOCOMP.Value:=0;
    //DM.TBProdutosPRO_PRECOCUSTOMEDIO.Value:=0;
    //DM.TBProdutosPRO_PRECOCUSTOULT.Value:=0;
    //DM.TBProdutosPRO_PRECOVENDA.Value:=0;
    //DM.TBProdutosPRO_PRECOVENDAMEDIO.Value:=0;
    //DM.TBProdutosPRO_PRECOVENDAULT.Value:=0;
    DM.TBProdutosPRO_PRODUCAO.Value:=San(Req.ContentFields.Field('PRO_PRODUCAO').AsString);
    DM.TBProdutosPRO_PRODUTOREAL.Value:=Req.ContentFields.Field('PRO_PRODUTOREAL').AsInteger;
    DM.TBProdutosPRO_PROFUNDIDADE.Value:=Req.ContentFields.Field('PRO_PROFUNDIDADE').AsInteger;
    DM.TBProdutosPRO_REGISTROMS.Value:=San(Req.ContentFields.Field('PRO_REGISTROMS').AsString);
    DM.TBProdutosPRO_STATUS.Value:=San(Req.ContentFields.Field('PRO_STATUS').AsString);
    DM.TBProdutosPRO_SUBSTITUICAOTRIB.Value:=San(Req.ContentFields.Field('PRO_SUBSTITUICAOTRIB').AsString);
    //DM.TBProdutosPRO_TABPRECO1.Value:=DM.TBTabPrecoTAB_DESCRICAO1.Value;
    //DM.TBProdutosPRO_TABPRECO2.Value:=DM.TBTabPrecoTAB_DESCRICAO2.Value;
    //DM.TBProdutosPRO_TABPRECO3.Value:=DM.TBTabPrecoTAB_DESCRICAO3.Value;
    //DM.TBProdutosPRO_TABPRECO4.Value:=DM.TBTabPrecoTAB_DESCRICAO4.Value;
    //DM.TBProdutosPRO_TABPRECO5.Value:=DM.TBTabPrecoTAB_DESCRICAO5.Value;
    //DM.TBProdutosPRO_TABPRECO6.Value:=DM.TBTabPrecoTAB_DESCRICAO6.Value;
    DM.TBProdutosPRO_TAMANHO.Value:=San(Req.ContentFields.Field('PRO_TAMANHO').AsString);
    DM.TBProdutosPRO_TIPO.Value:=San(Req.ContentFields.Field('PRO_TIPO').AsString);
    DM.TBProdutosPRO_TIPOISS.Value:=San(Req.ContentFields.Field('PRO_TIPOISS').AsString);
    DM.TBProdutosPRO_TIPOITEM.Value:=San(Req.ContentFields.Field('PRO_TIPOITEM').AsString);
    DM.TBProdutosPRO_TRIBUTO.Value:=San(Req.ContentFields.Field('PRO_TRIBUTO').AsString);
    DM.TBProdutosPRO_TROCA.Value:=San(Req.ContentFields.Field('PRO_TROCA').AsString);
    DM.TBProdutosPRO_UNIDADE.Value:=PRO_UNIDADE;
    DM.TBProdutosPRO_USUARIO.Value:=Usuario.GetValue<String>('USU_APELIDO');
    {$ENDREGION}
    DM.TBProdutos.Post;

    Registro:=DM.TBProdutos.ToJSONObject;
    Retorno:=TJSONObject.Create;
    Retorno.AddPair('erro','N');
    Retorno.AddPair('msg',Registro);

    Result:=Retorno;

  except on ex:Exception do
    begin
      FormMain.Logar(PrefixLog+'(atualizar) exception: '+ex.Message);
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
  PRO_NOME, PRO_UNIDADE: String;
  PRO_FAMILIA, PRO_GRUPO, PRO_MARCA, PRO_FORNECEDOR: Integer;
begin
  Usuario:=nil;
  try
    PRO_NOME      :=San(Req.ContentFields.Field('PRO_NOME').AsString);
    PRO_FAMILIA   :=Req.ContentFields.Field('PRO_FAMILIA').AsInteger;
    PRO_GRUPO     :=Req.ContentFields.Field('PRO_GRUPO').AsInteger;
    PRO_MARCA     :=Req.ContentFields.Field('PRO_MARCA').AsInteger;
    PRO_FORNECEDOR:=Req.ContentFields.Field('PRO_FORNECEDOR').AsInteger;
    PRO_UNIDADE   :=San(Req.ContentFields.Field('PRO_UNIDADE').AsString);

    Obrigatorio(PRO_NOME,'NOME');
    Obrigatorio(PRO_FAMILIA.ToString,'Família','0');
    Obrigatorio(PRO_GRUPO.ToString,'Grupo','0');
    Obrigatorio(PRO_MARCA.ToString,'Marca','0');
    Obrigatorio(PRO_FORNECEDOR.ToString,'Fornecedor','0');
    Obrigatorio(PRO_UNIDADE,'Unidade');

    Usuario:=GetUserFromToken(Req);

    FormMain.Logar(PrefixLog+'(inserir) ');

    DM.TBTabPreco.Open;
    DM.TBParametros.Open;

    DM.TBProdutos.Open;
    DM.TBProdutos.Insert;
    {$REGION 'Campos Produtos'}
    DM.TBProdutosPRO_ALIQCOFINS.Value:=Req.ContentFields.Field('PRO_ALIQCOFINS').AsExtended;
    DM.TBProdutosPRO_ALIQCOFINSST.Value:=Req.ContentFields.Field('PRO_ALIQCOFINSST').AsExtended;
    DM.TBProdutosPRO_ALIQICMS.Value:=Req.ContentFields.Field('PRO_ALIQICMS').AsExtended;
    DM.TBProdutosPRO_ALIQICMSADICST.Value:=Req.ContentFields.Field('PRO_ALIQICMSADICST').AsExtended;
    DM.TBProdutosPRO_ALIQICMSRED.Value:=Req.ContentFields.Field('PRO_ALIQICMSRED').AsExtended;
    DM.TBProdutosPRO_ALIQICMSST.Value:=Req.ContentFields.Field('PRO_ALIQICMSST').AsExtended;
    DM.TBProdutosPRO_ALIQIPI.Value:=Req.ContentFields.Field('PRO_ALIQIPI').AsExtended;
    DM.TBProdutosPRO_ALIQISS.Value:=Req.ContentFields.Field('PRO_ALIQISS').AsExtended;
    DM.TBProdutosPRO_ALIQOUTROS.Value:=Req.ContentFields.Field('PRO_ALIQOUTROS').AsExtended;
    DM.TBProdutosPRO_ALIQPIS.Value:=Req.ContentFields.Field('PRO_ALIQPIS').AsExtended;
    DM.TBProdutosPRO_ALIQPISST.Value:=Req.ContentFields.Field('PRO_ALIQPISST').AsExtended;
    DM.TBProdutosPRO_ALTURA.Value:=Req.ContentFields.Field('PRO_ALTURA').AsInteger;
    DM.TBProdutosPRO_ATUALIZAR.Value:='S';
    DM.TBProdutosPRO_ATUALIZATABELA.Value:='S';
    DM.TBProdutosPRO_CEST.Value:=San(Req.ContentFields.Field('PRO_CEST').AsString);
    DM.TBProdutosPRO_CFOP.Value:=Req.ContentFields.Field('PRO_CFOP').AsInteger;
    DM.TBProdutosPRO_CFOPFORA.Value:=Req.ContentFields.Field('PRO_CFOPFORA').AsInteger;
    DM.TBProdutosPRO_CLASSFISCAL.Value:=San(Req.ContentFields.Field('PRO_CLASSFISCAL').AsString);
    //DM.TBProdutosPRO_CODIGO.Value:=
    DM.TBProdutosPRO_CODIGOBARRAS.Value:=San(Req.ContentFields.Field('PRO_CODIGOBARRAS').AsString);
    DM.TBProdutosPRO_CODIGOFAB.Value:=San(Req.ContentFields.Field('PRO_CODIGOFAB').AsString);
    DM.TBProdutosPRO_COMISSAO.Value:=Req.ContentFields.Field('PRO_COMISSAO').AsExtended;
    DM.TBProdutosPRO_COMPOEBASEICMS.Value:=San(Req.ContentFields.Field('PRO_COMPOEBASEICMS').AsString);
    DM.TBProdutosPRO_COMPOEBASEICMSST.Value:=San(Req.ContentFields.Field('PRO_COMPOEBASEICMSST').AsString);
    DM.TBProdutosPRO_COMPOSTO.Value:='N';
    DM.TBProdutosPRO_CONVERSAO.Value:=Req.ContentFields.Field('PRO_CONVERSAO').AsExtended;
    DM.TBProdutosPRO_CORSABOR.Value:=San(Req.ContentFields.Field('PRO_CORSABOR').AsString);
    DM.TBProdutosPRO_CSTCOFINS.Value:=Req.ContentFields.Field('PRO_CSTCOFINS').AsInteger;
    DM.TBProdutosPRO_CSTICMS.Value:=Req.ContentFields.Field('PRO_CSTICMS').AsInteger;
    DM.TBProdutosPRO_CSTIPI.Value:=Req.ContentFields.Field('PRO_CSTIPI').AsInteger;
    DM.TBProdutosPRO_CSTPIS.Value:=Req.ContentFields.Field('PRO_CSTPIS').AsInteger;
    DM.TBProdutosPRO_CUBICO.Value:=Req.ContentFields.Field('PRO_ALTURA').AsInteger * Req.ContentFields.Field('PRO_LARGURA').AsInteger * Req.ContentFields.Field('PRO_PROFUNDIDADE').AsInteger;
    DM.TBProdutosPRO_DESCMAX.Value:=Req.ContentFields.Field('PRO_DESCMAX').AsExtended;
    DM.TBProdutosPRO_DESCRICAO.Value:=San(Req.ContentFields.Field('PRO_DESCRICAO').AsString,0);
    DM.TBProdutosPRO_DTATUALIZACAO.Value:=Date;
    DM.TBProdutosPRO_DTCADASTRO.Value:=Date;
    //DM.TBProdutosPRO_DTULTCOMPRA.Value:=
    //DM.TBProdutosPRO_DTULTVENDA.Value:=
    DM.TBProdutosPRO_ENQUADRAMENTOIPI.Value:=Req.ContentFields.Field('PRO_ENQUADRAMENTOIPI').AsInteger;
    DM.TBProdutosPRO_ESTOQUEATUAL.Value:=0;
    DM.TBProdutosPRO_ESTOQUEMAX.Value:=Req.ContentFields.Field('PRO_ESTOQUEMAX').AsExtended;
    DM.TBProdutosPRO_ESTOQUEMIN.Value:=Req.ContentFields.Field('PRO_ESTOQUEMIN').AsExtended;
    DM.TBProdutosPRO_EXCECAO.Value:=Req.ContentFields.Field('PRO_EXCECAO').AsInteger;
    DM.TBProdutosPRO_FAMILIA.Value:=PRO_FAMILIA;
    DM.TBProdutosPRO_FCI.Value:=San(Req.ContentFields.Field('PRO_FCI').AsString);
    DM.TBProdutosPRO_FORNECEDOR.Value:=PRO_FORNECEDOR;
    DM.TBProdutosPRO_GENERO.Value:=Req.ContentFields.Field('PRO_GENERO').AsInteger;
    DM.TBProdutosPRO_GRUPO.Value:=PRO_GRUPO;
    DM.TBProdutosPRO_HRATUALIZACAO.Value:=Time;
    DM.TBProdutosPRO_HRCADASTRO.Value:=Time;
    DM.TBProdutosPRO_ICMSALIQUOTAPOR.Value:=San(Req.ContentFields.Field('PRO_ICMSALIQUOTAPOR').AsString);
    DM.TBProdutosPRO_INCENTIVOISS.Value:=San(Req.ContentFields.Field('PRO_INCENTIVOISS').AsString);
    DM.TBProdutosPRO_INDICADORISS.Value:=San(Req.ContentFields.Field('PRO_INDICADORISS').AsString);
    DM.TBProdutosPRO_INTERNET.Value:=San(Req.ContentFields.Field('PRO_INTERNET').AsString);
    DM.TBProdutosPRO_LARGURA.Value:=Req.ContentFields.Field('PRO_LARGURA').AsInteger;
    DM.TBProdutosPRO_LOCALIZACAO.Value:=San(Req.ContentFields.Field('PRO_LOCALIZACAO').AsString);
    DM.TBProdutosPRO_MARCA.Value:=PRO_MARCA;
    DM.TBProdutosPRO_MARGEM.Value:=DM.TBParametrosPAR_MARGEMPADRAO.Value;
    DM.TBProdutosPRO_MARGEM1.Value:=DM.TBTabPrecoTAB_MARGEM1.Value;
    DM.TBProdutosPRO_MARGEM2.Value:=DM.TBTabPrecoTAB_MARGEM2.Value;
    DM.TBProdutosPRO_MARGEM3.Value:=DM.TBTabPrecoTAB_MARGEM3.Value;
    DM.TBProdutosPRO_MARGEM4.Value:=DM.TBTabPrecoTAB_MARGEM4.Value;
    DM.TBProdutosPRO_MARGEM5.Value:=DM.TBTabPrecoTAB_MARGEM5.Value;
    DM.TBProdutosPRO_MARGEM6.Value:=DM.TBTabPrecoTAB_MARGEM6.Value;
    AplicarMarkup(DM,SoNumeros(Req.ContentFields.Field('PRO_MARKUPCODIGO').AsString),False); //indice do cadastro do markup.
    DM.TBProdutosPRO_MODICMS.Value:=Trim(Req.ContentFields.Field('PRO_MODICMS').AsString);
    DM.TBProdutosPRO_MODICMSST.Value:=Trim(Req.ContentFields.Field('PRO_MODICMSST').AsString);
    DM.TBProdutosPRO_NOME.Value:=PRO_NOME;
    DM.TBProdutosPRO_OBSERVACOES.Value:=San(Req.ContentFields.Field('PRO_OBSERVACOES').AsString,0);
    DM.TBProdutosPRO_OFERTA.Value:=San(Req.ContentFields.Field('PRO_OFERTA').AsString);
    DM.TBProdutosPRO_ORIGEM.Value:=San(Req.ContentFields.Field('PRO_ORIGEM').AsString);
    DM.TBProdutosPRO_PALAVRASCHAVE.Value:=San(Req.ContentFields.Field('PRO_PALAVRASCHAVE').AsString);
    DM.TBProdutosPRO_PESAVEL.Value:=San(Req.ContentFields.Field('PRO_PESAVEL').AsString);
    DM.TBProdutosPRO_PESO.Value:=Req.ContentFields.Field('PRO_PESO').AsExtended;
    DM.TBProdutosPRO_PRECO1.Value:=0;
    DM.TBProdutosPRO_PRECO2.Value:=0;
    DM.TBProdutosPRO_PRECO3.Value:=0;
    DM.TBProdutosPRO_PRECO4.Value:=0;
    DM.TBProdutosPRO_PRECO5.Value:=0;
    DM.TBProdutosPRO_PRECO6.Value:=0;
    DM.TBProdutosPRO_PRECOCUSTO.Value:=0;
    DM.TBProdutosPRO_PRECOCUSTOCOMP.Value:=0;
    DM.TBProdutosPRO_PRECOCUSTOMEDIO.Value:=0;
    DM.TBProdutosPRO_PRECOCUSTOULT.Value:=0;
    DM.TBProdutosPRO_PRECOVENDA.Value:=0;
    DM.TBProdutosPRO_PRECOVENDAMEDIO.Value:=0;
    DM.TBProdutosPRO_PRECOVENDAULT.Value:=0;
    DM.TBProdutosPRO_PRODUCAO.Value:=San(Req.ContentFields.Field('PRO_PRODUCAO').AsString);
    DM.TBProdutosPRO_PRODUTOREAL.Value:=Req.ContentFields.Field('PRO_PRODUTOREAL').AsInteger;
    DM.TBProdutosPRO_PROFUNDIDADE.Value:=Req.ContentFields.Field('PRO_PROFUNDIDADE').AsInteger;
    DM.TBProdutosPRO_REGISTROMS.Value:=San(Req.ContentFields.Field('PRO_REGISTROMS').AsString);
    DM.TBProdutosPRO_REGRAFISCAL.Value:=LerRegraFiscal(DM,Req,DM.TBParametrosPAR_REGRAFISCALPADRAO.Value); //vazio = regra padrao.
    DM.TBProdutosPRO_STATUS.Value:=San(Req.ContentFields.Field('PRO_STATUS').AsString);
    DM.TBProdutosPRO_SUBSTITUICAOTRIB.Value:=San(Req.ContentFields.Field('PRO_SUBSTITUICAOTRIB').AsString);
    DM.TBProdutosPRO_TABPRECO1.Value:=DM.TBTabPrecoTAB_DESCRICAO1.Value;
    DM.TBProdutosPRO_TABPRECO2.Value:=DM.TBTabPrecoTAB_DESCRICAO2.Value;
    DM.TBProdutosPRO_TABPRECO3.Value:=DM.TBTabPrecoTAB_DESCRICAO3.Value;
    DM.TBProdutosPRO_TABPRECO4.Value:=DM.TBTabPrecoTAB_DESCRICAO4.Value;
    DM.TBProdutosPRO_TABPRECO5.Value:=DM.TBTabPrecoTAB_DESCRICAO5.Value;
    DM.TBProdutosPRO_TABPRECO6.Value:=DM.TBTabPrecoTAB_DESCRICAO6.Value;
    DM.TBProdutosPRO_TAMANHO.Value:=San(Req.ContentFields.Field('PRO_TAMANHO').AsString);
    DM.TBProdutosPRO_TIPO.Value:=San(Req.ContentFields.Field('PRO_TIPO').AsString);
    DM.TBProdutosPRO_TIPOISS.Value:=San(Req.ContentFields.Field('PRO_TIPOISS').AsString);
    DM.TBProdutosPRO_TIPOITEM.Value:=San(Req.ContentFields.Field('PRO_TIPOITEM').AsString);
    DM.TBProdutosPRO_TRIBUTO.Value:=San(Req.ContentFields.Field('PRO_TRIBUTO').AsString);
    DM.TBProdutosPRO_TROCA.Value:=San(Req.ContentFields.Field('PRO_TROCA').AsString);
    DM.TBProdutosPRO_UNIDADE.Value:=PRO_UNIDADE;
    DM.TBProdutosPRO_USUARIO.Value:=Usuario.GetValue<String>('USU_APELIDO');
    {$ENDREGION}
    DM.TBProdutos.Post;

    CriarAlmoxarifados(DM,DM.TBProdutosPRO_CODIGO.Value);

    Retorno:=TJSONObject.Create;
    Retorno.AddPair('erro','N');
    Retorno.AddPair('msg',DM.TBProdutos.ToJSONObject);

    DM.TBProdutos.Close;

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
  FreeAndNil(Usuario); //o GetUserFromToken cria um objeto novo a cada chamada.
end;

function Excluir(DM: TDMFirenet; Req: THorseRequest): TJSONObject;
var
  Retorno: TJSONObject;
  PRO_CODIGO: Integer;
begin
  try
    PRO_CODIGO:=SoNumeros(Req.ContentFields.Field('PRO_CODIGO').AsString);
    if PRO_CODIGO=0 then
    raise Exception.Create('Código não informado');

    FormMain.Logar(PrefixLog+'(excluir) '+PRO_CODIGO.ToString);

    DM.TBProdutos.Close;
    DM.TBProdutos.ParamByName('codigo').AsInteger:=PRO_CODIGO;
    DM.TBProdutos.Open;
    if DM.TBProdutos.IsEmpty then
    raise Exception.Create('Registro não encontrado.');

    DM.TBProdutos.Delete;

    Retorno:=TJSONObject.Create;
    Retorno.AddPair('erro','N');
    Retorno.AddPair('msg','Registro eliminado com sucesso.');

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

function Localizar(DM: TDMFirenet; Req: THorseRequest): TJSONObject;
var
  PRO_CODIGO: Integer;
  Retorno: TJSONObject;
begin
  try
    PRO_CODIGO:=Req.ContentFields.Field('PRO_CODIGO').AsInteger;
    if PRO_CODIGO.ToString='0' then
    raise Exception.Create('Código não informado');

    FormMain.Logar(PrefixLog+'(localizar) '+PRO_CODIGO.ToString);

    DM.Query1.Close;
    DM.Query1.SQL.Clear;
    DM.Query1.SQL.Add(
      'select PRO_ALIQCOFINS, PRO_ALIQCOFINSST, PRO_ALIQICMS, PRO_ALIQICMSADICST, PRO_ALIQICMSRED, PRO_ALIQICMSST, '+
      'PRO_ALIQIPI, PRO_ALIQPIS, PRO_ALIQPISST, PRO_CEST, PRO_CFOP, PRO_CFOPFORA, PRO_CLASSFISCAL, PRO_CODIGO, PRO_CODIGOBARRAS, PRO_CODIGOFAB, PRO_COMISSAO, PRO_COMPOEBASEICMS, '+
      'PRO_COMPOEBASEICMSST, PRO_COMPOSTO, PRO_CONVERSAO, PRO_CSTCOFINS, PRO_CSTICMS, PRO_CSTIPI, PRO_CSTPIS, PRO_DESCMAX, PRO_ENQUADRAMENTOIPI, PRO_ESTOQUEATUAL, PRO_EXCECAO, PRO_FCI, '+
      'PRO_INCENTIVOISS, PRO_INDICADORISS, PRO_LOCALIZACAO, PRO_MODICMS, PRO_MODICMSST, PRO_NOME, PRO_OBSERVACOES, PRO_ORIGEM, PRO_PESO, PRO_PRECOCUSTO, PRO_PRECOVENDA, PRO_PRECO1, '+
      'PRO_PRECO2, PRO_PRECO3, PRO_PRECO4, PRO_PRECO5, PRO_PRECO6, PRO_PRODUTOREAL, PRO_STATUS, PRO_TIPO, PRO_TIPOISS, PRO_UNIDADE, CLF_DESCRICAO, CLF_EXCECAO, GRU_DESCRICAO, '+
      'ICM_DESCRICAO, IPI_DESCRICAO, ISS_DESCRICAO, PIS.PIS_DESCRICAO as PIS_DESCRICAO, COFINS.PIS_DESCRICAO as PIS_DESCRICAO1 from PRODUTOS '+
      'left join GRUPOS on PRO_GRUPO=GRU_CODIGO '+
      'left join CLASSFISCAL on PRO_CLASSFISCAL=CLF_CODIGO and PRO_EXCECAO=CLF_EXCECAO '+
      'left join ICMS on PRO_CSTICMS=ICM_CODIGO '+
      'left join IPI on PRO_CSTIPI=IPI_CODIGO '+
      'left join ISS on PRO_TIPOISS=ISS_CODIGO '+
      'left join PISCOFINS as PIS on PRO_CSTPIS=PIS.PIS_CODIGO '+
      'left join PISCOFINS as COFINS on PRO_CSTCOFINS=COFINS.PIS_CODIGO '+
      'where PRO_CODIGO=:codigo'
    );
    DM.Query1.ParamByName('codigo').AsInteger:=PRO_CODIGO;
    DM.Query1.Open;
    if DM.Query1.IsEmpty then
    raise Exception.Create('Registro não localizado.');

    Retorno:=TJSONObject.Create;
    Retorno.AddPair('erro','N');
    Retorno.AddPair('msg',DM.Query1.ToJSONObject);
    DM.Query1.Close;

    Result:=Retorno;

  except on ex:exception do
    begin
      FormMain.Logar(PrefixLog+'(localizar) exception: '+ex.Message);
      Retorno:=TJSONObject.Create;
      Retorno.AddPair('erro','S');
      Retorno.AddPair('token','valido');
      Retorno.AddPair('msg',ex.Message);
      Result:=Retorno;
    end;
  end;
end;

function Estoque(DM: TDMFirenet; Req: THorseRequest): TJSONObject;
var
  PRO_CODIGO: Integer;
  Retorno: TJSONObject;
begin
  try
    PRO_CODIGO:=Req.ContentFields.Field('PRO_CODIGO').AsInteger;
    if PRO_CODIGO.ToString='0' then
    Exit;
    //raise Exception.Create('Código não informado');

    FormMain.Logar(PrefixLog+'(estoque) '+PRO_CODIGO.ToString);

    DM.Query1.Close;
    DM.Query1.SQL.Clear;
    DM.Query1.SQL.Add(
      'select PRQ_ALMOXARIFADO, PRQ_PRODUTO, PRQ_QUANTIDADE, ALM_DESCRICAO, ALM_STATUS from PRODUTOSQTDE '+
      'left join ALMOXARIFADOS on PRQ_ALMOXARIFADO=ALM_CODIGO where PRQ_PRODUTO=:codigo'
    );
    DM.Query1.ParamByName('codigo').AsInteger:=PRO_CODIGO;
    DM.Query1.Open;
    if DM.Query1.IsEmpty then
    raise Exception.Create('Registro não localizado.');

    Retorno:=TJSONObject.Create;
    Retorno.AddPair('erro','N');
    Retorno.AddPair('msg',DM.Query1.ToJSONArray);
    DM.Query1.Close;

    Result:=Retorno;

  except on ex:exception do
    begin
      FormMain.Logar(PrefixLog+'(estoque) exception: '+ex.Message);
      Retorno:=TJSONObject.Create;
      Retorno.AddPair('erro','S');
      Retorno.AddPair('token','valido');
      Retorno.AddPair('msg',ex.Message);
      Result:=Retorno;
    end;
  end;
end;

function Parametros(DM: TDMFirenet; Req: THorseRequest): TJSONObject;
var
  Retorno, Registro: TJSONObject;
begin
  try
    FormMain.Logar(PrefixLog+'(params)');

    DM.Query1.Close;
    DM.Query1.SQL.Clear;
    DM.Query1.SQL.Add(
      'select PAR_CFOPPADRAO, PAR_CFOPFORAPADRAO, PAR_CLASSFISCALPADRAO, PAR_CSTCOFINSPADRAO, PAR_CSTICMSPADRAO, PAR_CSTIPIPADRAO, PAR_CSTPISPADRAO, PAR_DESCMAXPADRAO, '+
      'PAR_ENQUADRAMENTOIPI, PAR_PROFAMILIA, PAR_PROFORNECEDOR, PAR_PROGRUPO, PAR_PROMARCA, PAR_MARGEMPADRAO, PAR_PROUNIDADE, PAR_REGRAFISCALPADRAO, PAR_ALMOXARIFADOPADRAO, PAR_USARMARKUP, ALM_DESCRICAO, '+
      'TAB_DESCRICAO1, TAB_DESCRICAO2, TAB_DESCRICAO3, TAB_DESCRICAO4, TAB_DESCRICAO5, TAB_DESCRICAO6, '+
      'TAB_MARGEM1, TAB_MARGEM2, TAB_MARGEM3, TAB_MARGEM4, TAB_MARGEM5, TAB_MARGEM6, FAM_DESCRICAO, GRU_DESCRICAO, MAR_DESCRICAO, '+
      'UNI_DESCRICAO, FOR_NOME, ICM_DESCRICAO, IPI_DESCRICAO, p.PIS_DESCRICAO, c.PIS_DESCRICAO as PIS_DESCRICAO1 from PARAMETROS '+
      'left join FAMILIAS on PAR_PROFAMILIA=FAM_CODIGO '+
      'left join GRUPOS on PAR_PROGRUPO=GRU_CODIGO '+
      'left join MARCAS on PAR_PROMARCA=MAR_CODIGO '+
      'left join UNIDADES on PAR_PROUNIDADE=UNI_CODIGO '+
      'left join FORNECEDORES on PAR_PROFORNECEDOR=FOR_CODIGO '+
      'left join ICMS on PAR_CSTICMSPADRAO=ICM_CODIGO '+
      'left join IPI on PAR_CSTIPIPADRAO=IPI_CODIGO '+
      'left join PISCOFINS p on PAR_CSTPISPADRAO=p.PIS_CODIGO '+
      'left join PISCOFINS c on PAR_CSTCOFINSPADRAO=c.PIS_CODIGO '+
      'left join ALMOXARIFADOS on PAR_ALMOXARIFADOPADRAO=ALM_CODIGO, '+
      'TABPRECO where PAR_CODIGO=1'
    );
    DM.Query1.Open;

    Registro:=DM.Query1.ToJSONObject;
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

function Duplicar(DM: TDMFirenet; Req: THorseRequest): TJSONObject;
var
  Retorno, Registro, Usuario: TJSONObject;
  PRO_CODIGO: Integer;
begin
  Usuario:=nil;
  try
    PRO_CODIGO:=Req.ContentFields.Field('PRO_CODIGO').AsInteger;
    if PRO_CODIGO.ToString='0' then
    raise Exception.Create('Código não informado');

    FormMain.Logar(PrefixLog+'(duplicar) '+PRO_CODIGO.ToString);

    Usuario:=GetUserFromToken(Req);

    DM.Query1.Close;
    DM.Query1.SQL.Clear;
    DM.Query1.SQL.Add('select * from PRODUTOS where PRO_CODIGO=:codigo');
    DM.Query1.ParamByName('codigo').AsInteger:=PRO_CODIGO;
    DM.Query1.Open;
    if DM.Query1.IsEmpty then
    raise Exception.Create('Produto não encontrado.');

    DM.TBProdutos.Open;
    DM.TBProdutos.Insert;
    {$REGION 'Campos do Produto'}
    DM.TBProdutosPRO_ALIQCOFINS.Value         :=DM.Query1.FieldByName('PRO_ALIQCOFINS').AsExtended;
    DM.TBProdutosPRO_ALIQCOFINSST.Value       :=DM.Query1.FieldByName('PRO_ALIQCOFINSST').AsExtended;
    DM.TBProdutosPRO_ALIQICMS.Value           :=DM.Query1.FieldByName('PRO_ALIQICMS').AsExtended;
    DM.TBProdutosPRO_ALIQICMSADICST.Value     :=DM.Query1.FieldByName('PRO_ALIQICMSADICST').AsExtended;
    DM.TBProdutosPRO_ALIQICMSRED.Value        :=DM.Query1.FieldByName('PRO_ALIQICMSRED').AsExtended;
    DM.TBProdutosPRO_ALIQICMSST.Value         :=DM.Query1.FieldByName('PRO_ALIQICMSST').AsExtended;
    DM.TBProdutosPRO_ALIQIPI.Value            :=DM.Query1.FieldByName('PRO_ALIQIPI').AsExtended;
    DM.TBProdutosPRO_ALIQISS.Value            :=DM.Query1.FieldByName('PRO_ALIQISS').AsExtended;
    DM.TBProdutosPRO_ALIQOUTROS.Value         :=DM.Query1.FieldByName('PRO_ALIQOUTROS').AsExtended;
    DM.TBProdutosPRO_ALIQPIS.Value            :=DM.Query1.FieldByName('PRO_ALIQPIS').AsExtended;
    DM.TBProdutosPRO_ALIQPISST.Value          :=DM.Query1.FieldByName('PRO_ALIQPISST').AsExtended;
    DM.TBProdutosPRO_ALTURA.Value             :=DM.Query1.FieldByName('PRO_ALTURA').AsInteger;
    DM.TBProdutosPRO_ATUALIZAR.Value          :='S';
    DM.TBProdutosPRO_ATUALIZATABELA.Value     :=DM.Query1.FieldByName('PRO_ATUALIZATABELA').AsString;
    DM.TBProdutosPRO_CEST.Value               :=DM.Query1.FieldByName('PRO_CEST').AsString;
    DM.TBProdutosPRO_CFOP.Value               :=DM.Query1.FieldByName('PRO_CFOP').AsInteger;
    DM.TBProdutosPRO_CFOPFORA.Value           :=DM.Query1.FieldByName('PRO_CFOPFORA').AsInteger;
    DM.TBProdutosPRO_CLASSFISCAL.Value        :=DM.Query1.FieldByName('PRO_CLASSFISCAL').AsString;
    //DM.TBProdutosPRO_CODIGO.Value:=
    DM.TBProdutosPRO_CODIGOBARRAS.Value       :=DM.Query1.FieldByName('PRO_CODIGOBARRAS').AsString;
    DM.TBProdutosPRO_CODIGOFAB.Value          :=DM.Query1.FieldByName('PRO_CODIGOFAB').AsString;
    DM.TBProdutosPRO_COMISSAO.Value           :=DM.Query1.FieldByName('PRO_COMISSAO').AsExtended;
    DM.TBProdutosPRO_COMPOEBASEICMS.Value     :=DM.Query1.FieldByName('PRO_COMPOEBASEICMS').AsString;
    DM.TBProdutosPRO_COMPOEBASEICMSST.Value   :=DM.Query1.FieldByName('PRO_COMPOEBASEICMSST').AsString;
    DM.TBProdutosPRO_COMPOSTO.Value           :=DM.Query1.FieldByName('PRO_COMPOSTO').AsString;
    DM.TBProdutosPRO_CONVERSAO.Value          :=DM.Query1.FieldByName('PRO_CONVERSAO').AsExtended;
    DM.TBProdutosPRO_CORSABOR.Value           :=DM.Query1.FieldByName('PRO_CORSABOR').AsString;
    DM.TBProdutosPRO_CSTCOFINS.Value          :=DM.Query1.FieldByName('PRO_CSTCOFINS').AsInteger;
    DM.TBProdutosPRO_CSTICMS.Value            :=DM.Query1.FieldByName('PRO_CSTICMS').AsInteger;
    DM.TBProdutosPRO_CSTIPI.Value             :=DM.Query1.FieldByName('PRO_CSTIPI').AsInteger;
    DM.TBProdutosPRO_CSTPIS.Value             :=DM.Query1.FieldByName('PRO_CSTPIS').AsInteger;
    DM.TBProdutosPRO_CUBICO.Value             :=DM.Query1.FieldByName('PRO_CUBICO').AsInteger;
    DM.TBProdutosPRO_DESCMAX.Value            :=DM.Query1.FieldByName('PRO_DESCMAX').AsExtended;
    DM.TBProdutosPRO_DESCRICAO.Value          :=DM.Query1.FieldByName('PRO_DESCRICAO').AsString;
    DM.TBProdutosPRO_DTATUALIZACAO.Value      :=Date;
    DM.TBProdutosPRO_DTCADASTRO.Value         :=Date;
    //DM.TBProdutosPRO_DTULTCOMPRA.Value:=
    //DM.TBProdutosPRO_DTULTVENDA.Value:=
    DM.TBProdutosPRO_ENQUADRAMENTOIPI.Value   :=DM.Query1.FieldByName('PRO_ENQUADRAMENTOIPI').AsInteger;
    DM.TBProdutosPRO_ESTOQUEATUAL.Value       :=0;
    DM.TBProdutosPRO_ESTOQUEMAX.Value         :=DM.Query1.FieldByName('PRO_ESTOQUEMAX').AsExtended;
    DM.TBProdutosPRO_ESTOQUEMIN.Value         :=DM.Query1.FieldByName('PRO_ESTOQUEMIN').AsExtended;
    DM.TBProdutosPRO_EXCECAO.Value            :=DM.Query1.FieldByName('PRO_EXCECAO').AsInteger;
    DM.TBProdutosPRO_FAMILIA.Value            :=DM.Query1.FieldByName('PRO_FAMILIA').AsInteger;
    DM.TBProdutosPRO_FCI.Value                :=DM.Query1.FieldByName('PRO_FCI').AsString;
    DM.TBProdutosPRO_FORNECEDOR.Value         :=DM.Query1.FieldByName('PRO_FORNECEDOR').AsInteger;
    DM.TBProdutosPRO_GENERO.Value             :=DM.Query1.FieldByName('PRO_GENERO').AsInteger;
    DM.TBProdutosPRO_GRUPO.Value              :=DM.Query1.FieldByName('PRO_GRUPO').AsInteger;
    DM.TBProdutosPRO_HRATUALIZACAO.Value      :=Time;
    DM.TBProdutosPRO_HRCADASTRO.Value         :=Time;
    DM.TBProdutosPRO_ICMSALIQUOTAPOR.Value    :=DM.Query1.FieldByName('PRO_ICMSALIQUOTAPOR').AsString;
    DM.TBProdutosPRO_INCENTIVOISS.Value       :=DM.Query1.FieldByName('PRO_INCENTIVOISS').AsString;
    DM.TBProdutosPRO_INDICADORISS.Value       :=DM.Query1.FieldByName('PRO_INDICADORISS').AsString;
    DM.TBProdutosPRO_INTERNET.Value           :=DM.Query1.FieldByName('PRO_INTERNET').AsString;
    DM.TBProdutosPRO_LARGURA.Value            :=DM.Query1.FieldByName('PRO_LARGURA').AsInteger;
    DM.TBProdutosPRO_LOCALIZACAO.Value        :=DM.Query1.FieldByName('PRO_LOCALIZACAO').AsString;
    DM.TBProdutosPRO_MARCA.Value              :=DM.Query1.FieldByName('PRO_MARCA').AsInteger;
    DM.TBProdutosPRO_MARGEM.Value             :=DM.Query1.FieldByName('PRO_MARGEM').AsExtended;
    DM.TBProdutosPRO_MARGEM1.Value            :=DM.Query1.FieldByName('PRO_MARGEM1').AsExtended;
    DM.TBProdutosPRO_MARGEM2.Value            :=DM.Query1.FieldByName('PRO_MARGEM2').AsExtended;
    DM.TBProdutosPRO_MARGEM3.Value            :=DM.Query1.FieldByName('PRO_MARGEM3').AsExtended;
    DM.TBProdutosPRO_MARGEM4.Value            :=DM.Query1.FieldByName('PRO_MARGEM4').AsExtended;
    DM.TBProdutosPRO_MARGEM5.Value            :=DM.Query1.FieldByName('PRO_MARGEM5').AsExtended;
    DM.TBProdutosPRO_MARGEM6.Value            :=DM.Query1.FieldByName('PRO_MARGEM6').AsExtended;
    DM.TBProdutosPRO_MARKUP.Value             :=DM.Query1.FieldByName('PRO_MARKUP').AsExtended;
    DM.TBProdutosPRO_MARKUPCODIGO.Value       :=DM.Query1.FieldByName('PRO_MARKUPCODIGO').AsInteger;
    DM.TBProdutosPRO_MODICMS.Value            :=DM.Query1.FieldByName('PRO_MODICMS').AsString;
    DM.TBProdutosPRO_MODICMSST.Value          :=DM.Query1.FieldByName('PRO_MODICMSST').AsString;
    DM.TBProdutosPRO_NOME.Value               :=DM.Query1.FieldByName('PRO_NOME').AsString;
    DM.TBProdutosPRO_OBSERVACOES.Value        :=DM.Query1.FieldByName('PRO_OBSERVACOES').AsString;
    DM.TBProdutosPRO_OFERTA.Value             :=DM.Query1.FieldByName('PRO_OFERTA').AsString;
    DM.TBProdutosPRO_ORIGEM.Value             :=DM.Query1.FieldByName('PRO_ORIGEM').AsString;
    DM.TBProdutosPRO_PALAVRASCHAVE.Value      :=DM.Query1.FieldByName('PRO_PALAVRASCHAVE').AsString;
    DM.TBProdutosPRO_PESAVEL.Value            :=DM.Query1.FieldByName('PRO_PESAVEL').AsString;
    DM.TBProdutosPRO_PESO.Value               :=DM.Query1.FieldByName('PRO_PESO').AsExtended;
    DM.TBProdutosPRO_PRECO1.Value             :=DM.Query1.FieldByName('PRO_PRECO1').AsExtended;
    DM.TBProdutosPRO_PRECO2.Value             :=DM.Query1.FieldByName('PRO_PRECO2').AsExtended;
    DM.TBProdutosPRO_PRECO3.Value             :=DM.Query1.FieldByName('PRO_PRECO3').AsExtended;
    DM.TBProdutosPRO_PRECO4.Value             :=DM.Query1.FieldByName('PRO_PRECO4').AsExtended;
    DM.TBProdutosPRO_PRECO5.Value             :=DM.Query1.FieldByName('PRO_PRECO5').AsExtended;
    DM.TBProdutosPRO_PRECO6.Value             :=DM.Query1.FieldByName('PRO_PRECO6').AsExtended;
    DM.TBProdutosPRO_PRECOCUSTO.Value         :=DM.Query1.FieldByName('PRO_PRECOCUSTO').AsExtended;
    DM.TBProdutosPRO_PRECOCUSTOCOMP.Value     :=DM.Query1.FieldByName('PRO_PRECOCUSTOCOMP').AsExtended;
    //DM.TBProdutosPRO_PRECOCUSTOMEDIO.Value    :=DM.Query1.FieldByName('PRO_PRECOCUSTOMEDIO').AsExtended;
    //DM.TBProdutosPRO_PRECOCUSTOULT.Value      :=DM.Query1.FieldByName('PRO_PRECOCUSTOULT').AsExtended;
    DM.TBProdutosPRO_PRECOVENDA.Value         :=DM.Query1.FieldByName('PRO_PRECOVENDA').AsExtended;
    //DM.TBProdutosPRO_PRECOVENDAMEDIO.Value    :=DM.Query1.FieldByName('PRO_PRECOVENDAMEDIO').AsExtended;
    //DM.TBProdutosPRO_PRECOVENDAULT.Value      :=DM.Query1.FieldByName('PRO_PRECOVENDAULT').AsExtended;
    DM.TBProdutosPRO_PRODUCAO.Value           :=DM.Query1.FieldByName('PRO_PRODUCAO').AsString;
    DM.TBProdutosPRO_PRODUTOREAL.Value        :=DM.Query1.FieldByName('PRO_PRODUTOREAL').AsInteger;
    DM.TBProdutosPRO_PROFUNDIDADE.Value       :=DM.Query1.FieldByName('PRO_PROFUNDIDADE').AsInteger;
    DM.TBProdutosPRO_REGISTROMS.Value         :=DM.Query1.FieldByName('PRO_REGISTROMS').AsString;
    DM.TBProdutosPRO_REGRAFISCAL.Value        :=DM.Query1.FieldByName('PRO_REGRAFISCAL').AsInteger;
    DM.TBProdutosPRO_STATUS.Value             :=DM.Query1.FieldByName('PRO_STATUS').AsString;
    DM.TBProdutosPRO_SUBSTITUICAOTRIB.Value   :=DM.Query1.FieldByName('PRO_SUBSTITUICAOTRIB').AsString;
    DM.TBProdutosPRO_TABPRECO1.Value          :=DM.Query1.FieldByName('PRO_TABPRECO1').AsString;
    DM.TBProdutosPRO_TABPRECO2.Value          :=DM.Query1.FieldByName('PRO_TABPRECO2').AsString;
    DM.TBProdutosPRO_TABPRECO3.Value          :=DM.Query1.FieldByName('PRO_TABPRECO3').AsString;
    DM.TBProdutosPRO_TABPRECO4.Value          :=DM.Query1.FieldByName('PRO_TABPRECO4').AsString;
    DM.TBProdutosPRO_TABPRECO5.Value          :=DM.Query1.FieldByName('PRO_TABPRECO5').AsString;
    DM.TBProdutosPRO_TABPRECO6.Value          :=DM.Query1.FieldByName('PRO_TABPRECO6').AsString;
    DM.TBProdutosPRO_TAMANHO.Value            :=DM.Query1.FieldByName('PRO_TAMANHO').AsString;
    DM.TBProdutosPRO_TIPO.Value               :=DM.Query1.FieldByName('PRO_TIPO').AsString;
    DM.TBProdutosPRO_TIPOISS.Value            :=DM.Query1.FieldByName('PRO_TIPOISS').AsString;
    DM.TBProdutosPRO_TIPOITEM.Value           :=DM.Query1.FieldByName('PRO_TIPOITEM').AsString;
    DM.TBProdutosPRO_TRIBUTO.Value            :=DM.Query1.FieldByName('PRO_TRIBUTO').AsString;
    DM.TBProdutosPRO_TROCA.Value              :=DM.Query1.FieldByName('PRO_TROCA').AsString;
    DM.TBProdutosPRO_UNIDADE.Value            :=DM.Query1.FieldByName('PRO_UNIDADE').AsString;
    DM.TBProdutosPRO_USUARIO.Value            :=Usuario.GetValue<String>('USU_APELIDO');
//    DM.TBProdutosCLF_DESCRICAO.Value          :=DM.Query1.FieldByName('CLF_DESCRICAO').AsString;
//    DM.TBProdutosFAM_DESCRICAO.Value          :=DM.Query1.FieldByName('FAM_DESCRICAO').AsString;
//    DM.TBProdutosFOR_NOME.Value               :=DM.Query1.FieldByName('FOR_NOME').AsString;
//    DM.TBProdutosGRU_DESCRICAO.Value          :=DM.Query1.FieldByName('GRU_DESCRICAO').AsString;
//    DM.TBProdutosICM_CALCULACREDITOSN.Value   :=DM.Query1.FieldByName('ICM_CALCULACREDITOSN').AsString;
//    DM.TBProdutosICM_DESCRICAO.Value          :=DM.Query1.FieldByName('ICM_DESCRICAO').AsString;
//    DM.TBProdutosIPI_DESCRICAO.Value          :=DM.Query1.FieldByName('IPI_DESCRICAO').AsString;
//    DM.TBProdutosISS_DESCRICAO.Value          :=DM.Query1.FieldByName('ISS_DESCRICAO').AsString;
//    DM.TBProdutosMAR_DESCRICAO.Value          :=DM.Query1.FieldByName('MAR_DESCRICAO').AsString;
//    DM.TBProdutosPIS_DESCRICAO.Value          :=DM.Query1.FieldByName('PIS_DESCRICAO').AsString;
//    DM.TBProdutosUNI_DESCRICAO.Value          :=DM.Query1.FieldByName('UNI_DESCRICAO').AsString;
    {$ENDREGION}
    DM.TBProdutos.Post;

    PRO_CODIGO:=DM.TBProdutosPRO_CODIGO.Value;

    //fecha e abre a tabela do produto pra atualizar os campos comentados acima.
    DM.TBProdutos.Close;
    DM.TBProdutos.ParamByName('codigo').AsInteger:=PRO_CODIGO;
    DM.TBProdutos.Open;

    CriarAlmoxarifados(DM,DM.TBProdutosPRO_CODIGO.Value);

    Registro:=DM.TBProdutos.ToJSONObject;
    Retorno:=TJSONObject.Create;
    Retorno.AddPair('erro','N');
    Retorno.AddPair('msg',Registro);

    DM.Query1.Close;
    DM.TBProdutos.Close;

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

function CriarAlmoxarifados(DM: TDMFirenet; Produto: Integer): Boolean;
begin
  Result:=False;

  FormMain.Logar(PrefixLog+'CriarAlmoxarifados '+Produto.ToString);

  DM.Query1.Close;
  DM.Query1.SQL.Clear;
  DM.Query1.SQL.Add('select * from ALMOXARIFADOS order by ALM_CODIGO');
  DM.Query1.Open;

  if DM.Query1.IsEmpty then
  raise Exception.Create('Nenhum almoxarifado encontrado.');

  DM.Query2.Close;
  DM.Query2.SQL.Clear;
  DM.Query2.SQL.Add('insert into PRODUTOSQTDE (PRQ_PRODUTO, PRQ_ALMOXARIFADO, PRQ_QUANTIDADE) values (:produto, :almoxarifado, :quantidade)');

  DM.Query1.First;
  while not DM.Query1.Eof do
  begin
    DM.Query2.Close;
    DM.Query2.ParamByName('produto').AsInteger:=Produto;
    DM.Query2.ParamByName('almoxarifado').AsInteger:=DM.Query1.FieldByName('ALM_CODIGO').AsInteger;
    DM.Query2.ParamByName('quantidade').AsFMTBCD:=0;
    DM.Query2.ExecSQL;

    DM.Query1.Next;
  end;
  DM.Query1.Close;
  DM.Query2.Close;
  Result:=True;
end;

function RegraFiscal(DM: TDMFirenet; Req: THorseRequest): TJSONObject;
//op regrafiscal (livre): RGF_CODIGO. Campos da regra fiscal que a aba Reforma Tributaria mostra, com os nomes da TBProdutos (os joins
//dela com REGRASFISCAIS, CLASSTRIB IBSCBS/IS_ e CREDITOPRES), como o LocRegrasFiscaisExit do Firenet preenche.
var RGF_CODIGO: Integer;
begin
  try
    RGF_CODIGO:=SoNumeros(Req.ContentFields.Field('RGF_CODIGO').AsString);
    DM.Query1.Close;
    DM.Query1.SQL.Text:=
      'select RGF_CODIGO, RGF_DESCRICAO, RGF_ALIQCBS, RGF_ALIQIBSMUN, RGF_ALIQIBSUF, RGF_ALIQIS, RGF_CLASSTRIBIBSCBS, RGF_CLASSTRIBIS, '+
      'RGF_CREDITOPRES, RGF_CSTIBSCBS, RGF_CSTIS, CPR_APROPRIADFE, CPR_APROPRIAEVENTO, CPR_CBS, CPR_DEDUZTOTAL, CPR_DESCRICAO, CPR_IBS, '+
      'IBSCBS.CLT_DESCRICAO as CLT_DESCRICAO_IC, IBSCBS.CLT_ALIQCBSRED as CLT_ALIQCBSRED_IC, IBSCBS.CLT_ALIQIBSRED as CLT_ALIQIBSRED_IC, '+
      'IBSCBS.CLT_CREDITOPRESUMIDO as CLT_CREDITOPRESUMIDO_IC, IBSCBS.CLT_MONODIFERIMENTO as CLT_MONODIFERIMENTO_IC, '+
      'IBSCBS.CLT_MONOFASICO as CLT_MONOFASICO_IC, IBSCBS.CLT_MONORETENCAO as CLT_MONORETENCAO_IC, IBSCBS.CLT_MONORETIDO as CLT_MONORETIDO_IC, '+
      'IBSCBS.CLT_REDBASE as CLT_REDBASE_IC, IBSCBS.CLT_TRIBUTACAOREGULAR as CLT_TRIBUTACAOREGULAR_IC, '+
      'IS_.CLT_DESCRICAO as CLT_DESCRICAO_IS, IS_.CLT_ALIQCBSRED as CLT_ALIQCBSRED_IS, IS_.CLT_ALIQIBSRED as CLT_ALIQIBSRED_IS, '+
      'IS_.CLT_CREDITOPRESUMIDO as CLT_CREDITOPRESUMIDO_IS, IS_.CLT_MONODIFERIMENTO as CLT_MONODIFERIMENTO_IS, '+
      'IS_.CLT_MONOFASICO as CLT_MONOFASICO_IS, IS_.CLT_MONORETENCAO as CLT_MONORETENCAO_IS, IS_.CLT_MONORETIDO as CLT_MONORETIDO_IS, '+
      'IS_.CLT_REDBASE as CLT_REDBASE_IS, IS_.CLT_TRIBUTACAOREGULAR as CLT_TRIBUTACAOREGULAR_IS '+
      'from REGRASFISCAIS '+
      'left join CLASSTRIB IBSCBS on RGF_CLASSTRIBIBSCBS=IBSCBS.CLT_CODIGO '+
      'left join CLASSTRIB IS_ on RGF_CLASSTRIBIS=IS_.CLT_CODIGO '+
      'left join CREDITOPRES on RGF_CREDITOPRES=CPR_CODIGO '+
      'where RGF_CODIGO=:codigo';
    DM.Query1.ParamByName('codigo').AsInteger:=RGF_CODIGO;
    DM.Query1.Open;
    if DM.Query1.IsEmpty then
    raise Exception.Create('Regra fiscal '+RGF_CODIGO.ToString+' não encontrada.');
    Result:=TJSONObject.Create;
    Result.AddPair('erro','N');
    Result.AddPair('msg',DM.Query1.ToJSONObject);
    DM.Query1.Close;
  except on ex:Exception do
    begin
      FormMain.Logar(PrefixLog+'(regrafiscal) exception: '+ex.Message);
      Result:=TJSONObject.Create;
      Result.AddPair('erro','S');
      Result.AddPair('token','valido');
      Result.AddPair('msg',ex.Message);
    end;
  end;
end;
procedure AplicarMarkup(DM: TDMFirenet; Codigo: Integer; Recalcular: Boolean);
//grava o markup no produto em edicao (TBProdutos): PRO_MARKUPCODIGO e o indice do cadastro (MKP_MARKUP); 0 = sem markup, indice 1, como
//no AfterInsert do Firenet. Com Recalcular e o PAR_USARMARKUP='S', refaz os precos como o CalcularPrecos do FormProdutosPrecos do
//Firenet (que e onde o Firenet escolhe o markup): venda = custo / markup, a margem e os precos das 6 tabelas pelas margens delas.
var
  Indice: Extended;
  N: Integer;
begin
  Indice:=1;
  if Codigo<>0 then
  begin
    DM.Query1.Close;
    DM.Query1.SQL.Text:='select MKP_MARKUP from MARKUPS where MKP_CODIGO=:codigo';
    DM.Query1.ParamByName('codigo').AsInteger:=Codigo;
    DM.Query1.Open;
    if DM.Query1.IsEmpty then
    raise Exception.Create('Markup '+Codigo.ToString+' não encontrado.');
    Indice:=DM.Query1.FieldByName('MKP_MARKUP').AsExtended;
    DM.Query1.Close;
  end;
  DM.TBProdutosPRO_MARKUPCODIGO.Value:=Codigo;
  DM.TBProdutosPRO_MARKUP.AsExtended:=Indice;
  if not Recalcular then Exit;

  DM.TBParametros.Close;
  DM.TBParametros.ParamByName('codigo').AsInteger:=1;
  DM.TBParametros.Open;
  if DM.TBParametrosPAR_USARMARKUP.Value<>'S' then Exit; //custo + margem: o markup nao muda o preco.

  if (DM.TBProdutosPRO_PRECOCUSTO.AsExtended<>0) and (Indice<>0) then
  begin
    DM.TBProdutosPRO_PRECOVENDA.AsExtended:=Decimais(DM.TBProdutosPRO_PRECOCUSTO.AsExtended/Indice,8);
    DM.TBProdutosPRO_MARGEM.AsExtended:=Decimais(((DM.TBProdutosPRO_PRECOVENDA.AsExtended*100.00)/DM.TBProdutosPRO_PRECOCUSTO.AsExtended)-100,8);
  end else
  begin
    DM.TBProdutosPRO_PRECOVENDA.AsExtended:=0;
    DM.TBProdutosPRO_MARGEM.AsExtended:=0;
  end;
  //precos das tabelas de venda.
  for N:=1 to 6 do
  DM.TBProdutos.FieldByName('PRO_PRECO'+N.ToString).AsExtended:=Decimais(DM.TBProdutosPRO_PRECOVENDA.AsExtended+
    ((DM.TBProdutosPRO_PRECOVENDA.AsExtended/100.00)*DM.TBProdutos.FieldByName('PRO_MARGEM'+N.ToString).AsExtended),8);
end;

function LerRegraFiscal(DM: TDMFirenet; Req: THorseRequest; Padrao: Integer): Integer;
//PRO_REGRAFISCAL da tela. E obrigatorio no banco (NOT NULL, FK para REGRASFISCAIS): vazio usa o Padrao (no inserir, o
//PAR_REGRAFISCALPADRAO, como o AfterInsert do Firenet) e, sem ele, pede a regra.
begin
  Result:=SoNumeros(Req.ContentFields.Field('PRO_REGRAFISCAL').AsString);
  if Result=0 then Result:=Padrao;
  if Result=0 then
  raise Exception.Create('Informe a regra fiscal (aba Reforma Tributária).');
  DM.Query1.Close;
  DM.Query1.SQL.Text:='select RGF_CODIGO from REGRASFISCAIS where RGF_CODIGO=:codigo';
  DM.Query1.ParamByName('codigo').AsInteger:=Result;
  DM.Query1.Open;
  if DM.Query1.IsEmpty then
  raise Exception.Create('Regra fiscal '+Result.ToString+' não encontrada.');
  DM.Query1.Close;
end;

end.