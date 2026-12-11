//Atualizacoes:
//2026.12.08 - Criada: o menu Atualizar do FormProdutos do Firenet (e as telas que ele abre), ops de firenet/produtos.
//2026.12.08 - AtualizarCustoComposicaoProduto na interface (custo composicao de um produto), para o menu Composicao (ProdutosComposicao).
unit ProdutosAtualizar;

//##############################################################################
// Menu Atualizar do FormProdutos do Firenet. Ops de firenet/produtos         //
// (todas registradas no Firenet.Produtos, tela Produtos, "Atualizar: ..."):  //
//   atzcustocompostos  AtualizarCustoComposicaoDosProdutosCompostos1Click:   //
//                      PRO_PRECOCUSTOCOMP de todos os compostos (recursivo,  //
//                      AtualizarPrecoCustoProduto).                          //
//   atzdescmax         FormProdutosDescontoMaximo (todos, grupo ou familia). //
//   atzcustocomposicao AtualizarPrecoCustoComOCustoComposicao1Click.         //
//   atzminmax          FormProdutosEstoqueMinMax: ANALISAR=S calcula a       //
//                      grade; sem ele, aplica os ITENS.                      //
//   atzestoquesoma     AtualizarEstoqueAtualComASomaDosAlmoxarifados1Click.  //
//   atzprecovenda      FormProdutosPrecos (um produto): SIMULAR=S so calcula //
//                      (CalcularPrecos); sem ele, grava.                     //
//   atzreajuste        FormProdutosPrecosReajustar (todos, grupo, familia).  //
//   atztabelaproduto   AtualizarTabelaDePrecos1Click (um produto).           //
//   atzoutroscampos    FormProdutosAtualizar: PREVIA=S lista os produtos dos //
//                      filtros (o FormProdutosAtualizarGrid); sem ele, grava.//
//   atzrecalcmargem    RecalcularCampoMargem1Click.                          //
//   atztabelaprecos    FormProdutosTabPreco: tabelas marcadas nos produtos   //
//                      com PRO_ATUALIZATABELA=S.                             //
// O Atualizar Estoque Atual (FormProdutosEstoqueAtual) usa a op inserir de   //
// firenet/estoque, e a Tabela de Tributos para Cupom Fiscal nao foi portada  //
// (a TBTributos nao esta no DM do Phill).                                    //
// Os SQLs sao os do Firenet, por parametro: valor em conta vai com cast,     //
// porque o Firebird nao sabe o tipo de um parametro solto na expressao.      //
//##############################################################################

interface

uses System.SysUtils, System.JSON, Horse, DataModFirenet;

function AtzCustoCompostos(DM: TDMFirenet; Req: THorseRequest): TJSONObject;
function AtzDescMax(DM: TDMFirenet; Req: THorseRequest): TJSONObject;
function AtzCustoComposicao(DM: TDMFirenet; Req: THorseRequest): TJSONObject;
function AtzMinMax(DM: TDMFirenet; Req: THorseRequest): TJSONObject;
function AtzEstoqueSoma(DM: TDMFirenet; Req: THorseRequest): TJSONObject;
function AtzPrecoVenda(DM: TDMFirenet; Req: THorseRequest): TJSONObject;
function AtzReajuste(DM: TDMFirenet; Req: THorseRequest): TJSONObject;
function AtzTabelaProduto(DM: TDMFirenet; Req: THorseRequest): TJSONObject;
function AtzOutrosCampos(DM: TDMFirenet; Req: THorseRequest): TJSONObject;
function AtzRecalcMargem(DM: TDMFirenet; Req: THorseRequest): TJSONObject;
function AtzTabelaPrecos(DM: TDMFirenet; Req: THorseRequest): TJSONObject;
function AtualizarCustoComposicaoProduto(DM: TDMFirenet; Produto: Integer): Extended;

implementation
uses System.Classes, System.DateUtils, System.StrUtils, System.Generics.Collections, Data.DB, FireDAC.Comp.Client, FireDAC.Stan.Param,
  DataSet.Serialize, Main, Funcoes;

const
  PrefixLog='PRODUTOS.ATUALIZAR: ';
  NivelMaximo=30; //composicao dentro de composicao: mais que isso e composicao circular.

function RetornoOK(Msg: TJSONValue): TJSONObject;
begin
  Result:=TJSONObject.Create;
  Result.AddPair('erro','N');
  Result.AddPair('msg',Msg);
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

function Campo(Req: THorseRequest; const Nome: String): String;
begin
  Result:=Trim(Req.ContentFields.Field(Nome).AsString);
end;

function Numero(Req: THorseRequest; const Nome: String; Obrigatorio: Boolean = True): Extended;
//numero com ponto ou virgula decimal (o Angus manda com ponto).
var FS: TFormatSettings; Texto: String;
begin
  Texto:=StringReplace(Campo(Req,Nome),',','.',[rfReplaceAll]);
  FS:=TFormatSettings.Create;
  FS.DecimalSeparator:='.';
  FS.ThousandSeparator:=#0;
  if Texto='' then
  begin
    if Obrigatorio then raise Exception.Create('Informe o valor ('+Nome+').');
    Result:=0;
    Exit;
  end;
  if not TryStrToFloat(Texto,Result,FS) then
  raise Exception.Create('Valor inválido: '+Texto+'.');
end;

function Escopo(DM: TDMFirenet; Req: THorseRequest; out Descricao: String): String;
//ComboBox1 dos FormProdutosDescontoMaximo/FormProdutosPrecosReajustar: ESCOPO TODOS, GRUPO (GRUPO) ou FAMILIA (FAMILIA).
//Devolve o filtro com o parametro :escopo, que o ParamEscopo preenche.
var Tipo: String;
begin
  Tipo:=UpperCase(Campo(Req,'ESCOPO'));
  if Tipo='GRUPO' then
  begin
    if SoNumeros(Campo(Req,'GRUPO'))=0 then raise Exception.Create('Informe o grupo desejado.');
    Result:=' and PRO_GRUPO=:escopo';
    Descricao:='do grupo '+Campo(Req,'GRUPO');
  end else
  if Tipo='FAMILIA' then
  begin
    if SoNumeros(Campo(Req,'FAMILIA'))=0 then raise Exception.Create('Informe a família desejada.');
    Result:=' and PRO_FAMILIA=:escopo';
    Descricao:='da família '+Campo(Req,'FAMILIA');
  end else
  begin
    Result:='';
    Descricao:='de todos os produtos';
  end;
end;

procedure ParamEscopo(Q: TFDQuery; Req: THorseRequest);
begin
  if Q.FindParam('escopo')=nil then Exit;
  if UpperCase(Campo(Req,'ESCOPO'))='GRUPO' then Q.ParamByName('escopo').AsInteger:=SoNumeros(Campo(Req,'GRUPO')) else
  Q.ParamByName('escopo').AsInteger:=SoNumeros(Campo(Req,'FAMILIA'));
end;

procedure Executar(DM: TDMFirenet; const SQL: String);
begin
  DM.Query1.Close;
  DM.Query1.SQL.Text:=SQL;
  DM.Query1.ExecSQL;
end;

procedure AbrirTabPreco(DM: TDMFirenet);
begin
  DM.TBTabPreco.Close;
  DM.TBTabPreco.ParamByName('codigo').AsInteger:=1;
  DM.TBTabPreco.Open;
end;

procedure AtualizarProdutosTabPreco(DM: TDMFirenet);
//AtualizarProdutosTabPreco do FormProdutosPrecosReajustar: margens, descricoes e precos 1 a 6 pela tabela padrao, nos produtos com
//PRO_ATUALIZATABELA=S.
var N: Integer;
begin
  AbrirTabPreco(DM);
  DM.Query1.Close;
  DM.Query1.SQL.Text:='update PRODUTOS set '+
    'PRO_MARGEM1=:margem1, PRO_MARGEM2=:margem2, PRO_MARGEM3=:margem3, PRO_MARGEM4=:margem4, PRO_MARGEM5=:margem5, PRO_MARGEM6=:margem6, '+
    'PRO_TABPRECO1=:desc1, PRO_TABPRECO2=:desc2, PRO_TABPRECO3=:desc3, PRO_TABPRECO4=:desc4, PRO_TABPRECO5=:desc5, PRO_TABPRECO6=:desc6, '+
    'PRO_PRECO1=PRO_PRECOVENDA+((PRO_PRECOVENDA/100.00)*cast(:margem1 as numeric(18,8))), '+
    'PRO_PRECO2=PRO_PRECOVENDA+((PRO_PRECOVENDA/100.00)*cast(:margem2 as numeric(18,8))), '+
    'PRO_PRECO3=PRO_PRECOVENDA+((PRO_PRECOVENDA/100.00)*cast(:margem3 as numeric(18,8))), '+
    'PRO_PRECO4=PRO_PRECOVENDA+((PRO_PRECOVENDA/100.00)*cast(:margem4 as numeric(18,8))), '+
    'PRO_PRECO5=PRO_PRECOVENDA+((PRO_PRECOVENDA/100.00)*cast(:margem5 as numeric(18,8))), '+
    'PRO_PRECO6=PRO_PRECOVENDA+((PRO_PRECOVENDA/100.00)*cast(:margem6 as numeric(18,8))) '+
    'where PRO_ATUALIZATABELA=''S''';
  for N:=1 to 6 do
  begin
    DM.Query1.ParamByName('margem'+N.ToString).AsFMTBCD:=DM.TBTabPreco.FieldByName('TAB_MARGEM'+N.ToString).AsExtended;
    DM.Query1.ParamByName('desc'+N.ToString).AsString:=DM.TBTabPreco.FieldByName('TAB_DESCRICAO'+N.ToString).AsString;
  end;
  DM.Query1.ExecSQL;
end;

procedure Transacao(DM: TDMFirenet; Proc: TProc);
//roda varios comandos do Query1 numa transacao so.
begin
  if DM.TRQuery1.Active then DM.TRQuery1.Commit;
  DM.TRQuery1.StartTransaction;
  try
    Proc();
    DM.TRQuery1.Commit;
  except
    DM.TRQuery1.Rollback;
    raise;
  end;
end;

{$REGION 'Custo composicao dos compostos'}
function CustoComposicao(DM: TDMFirenet; Produto, Nivel: Integer; Feitos: TDictionary<Integer,Extended>): Extended;
//AtualizarPrecoCustoProduto do Firenet: soma o custo dos componentes (o composto dentro do composto e recalculado antes), grava no
//PRO_PRECOCUSTOCOMP do produto e devolve o valor. Feitos guarda os ja calculados nesta execucao.
var
  Q: TFDQuery;
  Itens: TList<TPair<Integer,Extended>>; //componente composto e quantidade.
  Custo: Extended;
  Item: TPair<Integer,Extended>;
begin
  if Feitos.TryGetValue(Produto,Result) then Exit;
  if Nivel>NivelMaximo then
  raise Exception.Create('A composição do produto '+Produto.ToString+' é circular (um produto dentro dele mesmo).');
  Custo:=0;
  Itens:=TList<TPair<Integer,Extended>>.Create;
  Q:=TFDQuery.Create(nil);
  try
    Q.Connection:=DM.FDConnection1;
    Q.SQL.Text:='select PRC_PRODUTOCOMP, PRC_QUANTIDADE, PRO_COMPOSTO, PRO_PRECOCUSTO from PRODUTOSCOMP '+
                'left join PRODUTOS on PRC_PRODUTOCOMP=PRO_CODIGO where PRC_PRODUTO=:codigo';
    Q.ParamByName('codigo').AsInteger:=Produto;
    Q.Open;
    while not Q.Eof do
    begin
      if Q.FieldByName('PRO_COMPOSTO').AsString='S' then
      Itens.Add(TPair<Integer,Extended>.Create(Q.FieldByName('PRC_PRODUTOCOMP').AsInteger,Q.FieldByName('PRC_QUANTIDADE').AsExtended)) else
      Custo:=Custo+(Q.FieldByName('PRO_PRECOCUSTO').AsExtended*Q.FieldByName('PRC_QUANTIDADE').AsExtended);
      Q.Next;
    end;
    Q.Close;
    //compostos dentro do composto: recalcula antes (recursivo) e usa o custo composicao novo.
    for Item in Itens do
    Custo:=Custo+(CustoComposicao(DM,Item.Key,Nivel+1,Feitos)*Item.Value);

    Q.SQL.Text:='update PRODUTOS set PRO_PRECOCUSTOCOMP=:custo where PRO_CODIGO=:codigo';
    Q.ParamByName('custo').AsFMTBCD:=Custo;
    Q.ParamByName('codigo').AsInteger:=Produto;
    Q.ExecSQL;
  finally
    Q.Free;
    Itens.Free;
  end;
  Feitos.AddOrSetValue(Produto,Custo);
  Result:=Custo;
end;

function AtzCustoCompostos(DM: TDMFirenet; Req: THorseRequest): TJSONObject;
var
  Feitos: TDictionary<Integer,Extended>;
  Lista: TList<Integer>;
  Codigo: Integer;
begin
  Feitos:=TDictionary<Integer,Extended>.Create;
  Lista:=TList<Integer>.Create;
  try
    try
      FormMain.Logar(PrefixLog+'(atzcustocompostos) por '+ApelidoUsuario(Req));
      DM.Query1.Close;
      DM.Query1.SQL.Text:='select PRO_CODIGO from PRODUTOS where PRO_COMPOSTO=''S'' order by PRO_CODIGO';
      DM.Query1.Open;
      while not DM.Query1.Eof do
      begin
        Lista.Add(DM.Query1.FieldByName('PRO_CODIGO').AsInteger);
        DM.Query1.Next;
      end;
      DM.Query1.Close;
      for Codigo in Lista do CustoComposicao(DM,Codigo,0,Feitos);
      Result:=RetornoOK(TJSONString.Create('Atualização completa: '+Lista.Count.ToString+' produto(s) composto(s).'));
    except on ex:Exception do
      begin
        FormMain.Logar(PrefixLog+'(atzcustocompostos) exception: '+ex.Message);
        Result:=RetornoErro(ex.Message);
      end;
    end;
  finally
    Lista.Free;
    Feitos.Free;
  end;
end;

function AtualizarCustoComposicaoProduto(DM: TDMFirenet; Produto: Integer): Extended;
//AtualizarPrecoCustoProduto do Firenet para um produto: grava e devolve o PRO_PRECOCUSTOCOMP (os compostos de dentro tambem).
var Feitos: TDictionary<Integer,Extended>;
begin
  Feitos:=TDictionary<Integer,Extended>.Create;
  try
    Result:=CustoComposicao(DM,Produto,0,Feitos);
  finally
    Feitos.Free;
  end;
end;
{$ENDREGION}

function AtzDescMax(DM: TDMFirenet; Req: THorseRequest): TJSONObject;
//FormProdutosDescontoMaximo: PERCENTUAL, ESCOPO, GRUPO e FAMILIA.
var Filtro, Descricao: String; Percentual: Extended;
begin
  try
    Percentual:=Numero(Req,'PERCENTUAL');
    Filtro:=Escopo(DM,Req,Descricao);
    FormMain.Logar(PrefixLog+'(atzdescmax) '+FloatToStr(Percentual)+'% '+Descricao+' por '+ApelidoUsuario(Req));
    DM.Query1.Close;
    DM.Query1.SQL.Text:='update PRODUTOS set PRO_DESCMAX=:percentual where 1=1'+Filtro;
    DM.Query1.ParamByName('percentual').AsFMTBCD:=Percentual;
    ParamEscopo(DM.Query1,Req);
    DM.Query1.ExecSQL;
    Result:=RetornoOK(TJSONString.Create('Desconto máximo atualizado ('+DM.Query1.RowsAffected.ToString+' produto(s)).'));
  except on ex:Exception do
    begin
      FormMain.Logar(PrefixLog+'(atzdescmax) exception: '+ex.Message);
      Result:=RetornoErro(ex.Message);
    end;
  end;
end;

function AtzCustoComposicao(DM: TDMFirenet; Req: THorseRequest): TJSONObject;
//AtualizarPrecoCustoComOCustoComposicao1Click: custo dos compostos = custo composicao e, em todos os produtos, preco de venda pelo
//custo + margem e as tabelas 1 a 6 pelas margens delas.
begin
  try
    FormMain.Logar(PrefixLog+'(atzcustocomposicao) por '+ApelidoUsuario(Req));
    Transacao(DM,procedure
    begin
      Executar(DM,'update PRODUTOS set PRO_PRECOCUSTO=PRO_PRECOCUSTOCOMP where PRO_COMPOSTO=''S''');
      Executar(DM,'update PRODUTOS set PRO_PRECOVENDA=PRO_PRECOCUSTO+(cast(PRO_PRECOCUSTO/100.00 as numeric(18,6))*PRO_MARGEM)');
      Executar(DM,'update PRODUTOS set '+
        'PRO_PRECO1=PRO_PRECOVENDA+(cast(PRO_PRECOVENDA/100.00 as numeric(18,6))*cast(PRO_MARGEM1 as numeric(18,4))), '+
        'PRO_PRECO2=PRO_PRECOVENDA+(cast(PRO_PRECOVENDA/100.00 as numeric(18,6))*cast(PRO_MARGEM2 as numeric(18,4))), '+
        'PRO_PRECO3=PRO_PRECOVENDA+(cast(PRO_PRECOVENDA/100.00 as numeric(18,6))*cast(PRO_MARGEM3 as numeric(18,4))), '+
        'PRO_PRECO4=PRO_PRECOVENDA+(cast(PRO_PRECOVENDA/100.00 as numeric(18,6))*cast(PRO_MARGEM4 as numeric(18,4))), '+
        'PRO_PRECO5=PRO_PRECOVENDA+(cast(PRO_PRECOVENDA/100.00 as numeric(18,6))*cast(PRO_MARGEM5 as numeric(18,4))), '+
        'PRO_PRECO6=PRO_PRECOVENDA+(cast(PRO_PRECOVENDA/100.00 as numeric(18,6))*cast(PRO_MARGEM6 as numeric(18,4)))');
    end);
    Result:=RetornoOK(TJSONString.Create('Atualização OK.'));
  except on ex:Exception do
    begin
      FormMain.Logar(PrefixLog+'(atzcustocomposicao) exception: '+ex.Message);
      Result:=RetornoErro(ex.Message);
    end;
  end;
end;

function AtzMinMax(DM: TDMFirenet; Req: THorseRequest): TJSONObject;
//FormProdutosEstoqueMinMax. ANALISAR=S (Analisar1Click): DATAINICIAL/DATAFINAL (aaaa-mm-dd), PERCMIN, PERCMAX, FAMILIA, GRUPO e
//MOVIMENTACAO (S = pela movimentacao de saida do estoque; N = pelas vendas finalizadas); devolve a grade. Sem ANALISAR
//(AplicarValoresMinimoEMaximo1Click): ITENS = JSON [{PRO_CODIGO, MIN, MAX}].
var
  Where: String;
  Meses, Minimo, Maximo, i: Integer;
  PercMin, PercMax, Quantidade, Media: Extended;
  DataInicial, DataFinal: TDate;
  Lista, Itens: TJSONArray;
  Item: TJSONObject;
  Valor: TJSONValue;
begin
  Itens:=nil;
  try
    if Campo(Req,'ANALISAR')='S' then
    begin
      PercMin:=Numero(Req,'PERCMIN');
      PercMax:=Numero(Req,'PERCMAX');
      DataInicial:=Req.ContentFields.Field('DATAINICIAL').AsDate;
      DataFinal:=Req.ContentFields.Field('DATAFINAL').AsDate;
      Meses:=MonthsBetween(DataInicial,DataFinal);
      if Meses<=0 then
      raise Exception.Create('O período informado deve conter mais de 1 (um) mês.');
      Where:='';
      if SoNumeros(Campo(Req,'FAMILIA'))<>0 then Where:=Where+' and PRO_FAMILIA=:familia';
      if SoNumeros(Campo(Req,'GRUPO'))<>0 then Where:=Where+' and PRO_GRUPO=:grupo';
      DM.Query1.Close;
      if Campo(Req,'MOVIMENTACAO')='S' then
      DM.Query1.SQL.Text:='select EST_PRODUTO as PRODUTO, PRO_NOME, sum(EST_QUANTIDADE) as QTDE from ESTOQUE '+
        'left join PRODUTOS on EST_PRODUTO=PRO_CODIGO '+
        'where (EST_DATA between :datainicial and :datafinal) and PRO_STATUS=''A'' and EST_TRANSACAO=''S'''+Where+' '+
        'group by EST_PRODUTO, PRO_NOME order by PRO_NOME' else
      DM.Query1.SQL.Text:='select VEI_PRODUTO as PRODUTO, PRO_NOME, sum(VEI_QUANTIDADE) as QTDE from VENDASITENS '+
        'left join VENDAS on VEI_VENDA=VED_CODIGO '+
        'left join PRODUTOS on VEI_PRODUTO=PRO_CODIGO '+
        'where (VED_DTEMISSAO between :datainicial and :datafinal) and PRO_STATUS=''A'' and VED_STATUS=''F'''+Where+' '+
        'group by VEI_PRODUTO, PRO_NOME order by PRO_NOME';
      DM.Query1.ParamByName('datainicial').AsDate:=DataInicial;
      DM.Query1.ParamByName('datafinal').AsDate:=DataFinal;
      if DM.Query1.FindParam('familia')<>nil then DM.Query1.ParamByName('familia').AsInteger:=SoNumeros(Campo(Req,'FAMILIA'));
      if DM.Query1.FindParam('grupo')<>nil then DM.Query1.ParamByName('grupo').AsInteger:=SoNumeros(Campo(Req,'GRUPO'));
      DM.Query1.Open;
      Lista:=TJSONArray.Create;
      while not DM.Query1.Eof do
      begin
        Quantidade:=DM.Query1.FieldByName('QTDE').AsExtended;
        Media:=Quantidade/Meses;
        Minimo:=Round(Media-((Media/100)*PercMin)); if Minimo<=0 then Minimo:=1;
        Maximo:=Round(((Media/100)*PercMax)+Media); if Maximo<=0 then Maximo:=1;
        Item:=TJSONObject.Create;
        Item.AddPair('PRO_CODIGO',TJSONNumber.Create(DM.Query1.FieldByName('PRODUTO').AsInteger));
        Item.AddPair('PRO_NOME',DM.Query1.FieldByName('PRO_NOME').AsString);
        Item.AddPair('QUANTIDADE',TJSONNumber.Create(Quantidade));
        Item.AddPair('MESES',TJSONNumber.Create(Meses));
        Item.AddPair('MEDIA',TJSONNumber.Create(Decimais(Media,4)));
        Item.AddPair('MIN',TJSONNumber.Create(Minimo));
        Item.AddPair('MAX',TJSONNumber.Create(Maximo));
        Lista.AddElement(Item);
        DM.Query1.Next;
      end;
      DM.Query1.Close;
      Result:=RetornoOK(Lista);
      Exit;
    end;

    //aplicar os valores.
    Valor:=TJSONObject.ParseJSONValue(Req.ContentFields.Field('ITENS').AsString);
    if not (Valor is TJSONArray) then
    begin
      Valor.Free;
      raise Exception.Create('Não há nenhum registro para ser aplicado as alterações.');
    end;
    Itens:=TJSONArray(Valor);
    if Itens.Count=0 then
    raise Exception.Create('Não há nenhum registro para ser aplicado as alterações.');
    FormMain.Logar(PrefixLog+'(atzminmax) aplicar '+Itens.Count.ToString+' produto(s) por '+ApelidoUsuario(Req));
    Transacao(DM,procedure
    var j: Integer;
    begin
      DM.Query1.Close;
      DM.Query1.SQL.Text:='update PRODUTOS set PRO_ESTOQUEMIN=:min, PRO_ESTOQUEMAX=:max where PRO_CODIGO=:codigo';
      for j:=0 to Itens.Count-1 do
      begin
        DM.Query1.ParamByName('codigo').AsInteger:=Itens.Items[j].GetValue<Integer>('PRO_CODIGO',0);
        DM.Query1.ParamByName('min').AsInteger:=Itens.Items[j].GetValue<Integer>('MIN',0);
        DM.Query1.ParamByName('max').AsInteger:=Itens.Items[j].GetValue<Integer>('MAX',0);
        DM.Query1.ExecSQL;
      end;
    end);
    i:=Itens.Count;
    Result:=RetornoOK(TJSONString.Create('Valores ajustados com sucesso ('+i.ToString+' produto(s)).'));
  except on ex:Exception do
    begin
      FormMain.Logar(PrefixLog+'(atzminmax) exception: '+ex.Message);
      Result:=RetornoErro(ex.Message);
    end;
  end;
  Itens.Free;
end;

function AtzEstoqueSoma(DM: TDMFirenet; Req: THorseRequest): TJSONObject;
//AtualizarEstoqueAtualComASomaDosAlmoxarifados1Click: PRO_ESTOQUEATUAL de todos = soma das quantidades nos almoxarifados.
begin
  try
    FormMain.Logar(PrefixLog+'(atzestoquesoma) por '+ApelidoUsuario(Req));
    Executar(DM,'update PRODUTOS set PRO_ESTOQUEATUAL=(select coalesce(sum(PRQ_QUANTIDADE),0) from PRODUTOSQTDE where PRQ_PRODUTO=PRO_CODIGO)');
    Result:=RetornoOK(TJSONString.Create('Produtos atualizados.'));
  except on ex:Exception do
    begin
      FormMain.Logar(PrefixLog+'(atzestoquesoma) exception: '+ex.Message);
      Result:=RetornoErro(ex.Message);
    end;
  end;
end;

{$REGION 'Preco de venda de um produto'}
function AtzPrecoVenda(DM: TDMFirenet; Req: THorseRequest): TJSONObject;
//FormProdutosPrecos: PRO_CODIGO, PRO_PRECOCUSTO, PRO_MARGEM, PRO_PRECOVENDA, PRO_MARKUPCODIGO, PRO_ATUALIZATABELA, PRO_TABPRECO1..6,
//PRO_MARGEM1..6 e ORIGEM (o campo digitado: VENDA recalcula a margem pelo preco, como o DBEdit3Exit). Depois o CalcularPrecos: com o
//PAR_USARMARKUP=S, venda = custo / markup; senao venda = custo + margem; e os precos 1 a 6 pelas margens. SIMULAR=S so devolve os
//valores calculados; sem ele, grava (PngBitBtn1Click: PRO_ATUALIZAR=S e auditoria).
var
  PRO_CODIGO, Markup, N: Integer;
  Custo, Margem, Venda, IndiceMarkup: Extended;
  UsarMarkup: Boolean;
  Calculado: TJSONObject;
  Simular: Boolean;
  MargensN: array[1..6] of Extended;
  PrecosN: array[1..6] of Extended;
begin
  try
    PRO_CODIGO:=SoNumeros(Campo(Req,'PRO_CODIGO'));
    Simular:=Campo(Req,'SIMULAR')='S';
    Custo:=Numero(Req,'PRO_PRECOCUSTO',False);
    Margem:=Numero(Req,'PRO_MARGEM',False);
    Venda:=Numero(Req,'PRO_PRECOVENDA',False);
    Markup:=SoNumeros(Campo(Req,'PRO_MARKUPCODIGO'));
    for N:=1 to 6 do MargensN[N]:=Numero(Req,'PRO_MARGEM'+N.ToString,False);

    DM.TBParametros.Close;
    DM.TBParametros.ParamByName('codigo').AsInteger:=1;
    DM.TBParametros.Open;
    UsarMarkup:=DM.TBParametrosPAR_USARMARKUP.Value='S';

    //indice do markup pelo cadastro (0 = sem markup, indice 1).
    IndiceMarkup:=1;
    if Markup<>0 then
    begin
      DM.Query1.Close;
      DM.Query1.SQL.Text:='select MKP_MARKUP from MARKUPS where MKP_CODIGO=:codigo';
      DM.Query1.ParamByName('codigo').AsInteger:=Markup;
      DM.Query1.Open;
      if DM.Query1.IsEmpty then raise Exception.Create('Markup '+Markup.ToString+' não encontrado.');
      IndiceMarkup:=DM.Query1.FieldByName('MKP_MARKUP').AsExtended;
      DM.Query1.Close;
    end;

    //DBEdit3Exit: preco digitado recalcula a margem.
    if UpperCase(Campo(Req,'ORIGEM'))='VENDA' then
    begin
      if Custo<>0 then Margem:=Decimais(((Venda*100.00)/Custo)-100,8) else Margem:=0;
    end;

    //CalcularPrecos.
    if UsarMarkup then
    begin
      if (Custo<>0) and (IndiceMarkup<>0) then
      begin
        Venda:=Decimais(Custo/IndiceMarkup,8);
        Margem:=Decimais(((Venda*100.00)/Custo)-100,8);
      end else
      begin
        Venda:=0;
        Margem:=0;
      end;
    end else
    Venda:=Decimais(Custo+((Custo/100.00)*Margem),8);
    for N:=1 to 6 do PrecosN[N]:=Decimais(Venda+((Venda/100.00)*MargensN[N]),8);

    Calculado:=TJSONObject.Create;
    Calculado.AddPair('PRO_PRECOCUSTO',TJSONNumber.Create(Custo));
    Calculado.AddPair('PRO_MARGEM',TJSONNumber.Create(Margem));
    Calculado.AddPair('PRO_PRECOVENDA',TJSONNumber.Create(Venda));
    Calculado.AddPair('PRO_MARKUP',TJSONNumber.Create(IndiceMarkup));
    Calculado.AddPair('USARMARKUP',IfThen(UsarMarkup,'S','N'));
    for N:=1 to 6 do Calculado.AddPair('PRO_PRECO'+N.ToString,TJSONNumber.Create(PrecosN[N]));
    if Simular then
    begin
      Result:=RetornoOK(Calculado);
      Exit;
    end;
    Calculado.Free;

    if PRO_CODIGO=0 then raise Exception.Create('Nenhum produto selecionado.');
    DM.TBProdutos.Close;
    DM.TBProdutos.ParamByName('codigo').AsInteger:=PRO_CODIGO;
    DM.TBProdutos.Open;
    if DM.TBProdutos.IsEmpty then raise Exception.Create('Produto não encontrado.');
    FormMain.Logar(PrefixLog+'(atzprecovenda) '+PRO_CODIGO.ToString+' por '+ApelidoUsuario(Req));
    DM.TBProdutos.Edit;
    try
      DM.TBProdutosPRO_PRECOCUSTO.AsExtended:=Custo;
      DM.TBProdutosPRO_MARGEM.AsExtended:=Margem;
      DM.TBProdutosPRO_PRECOVENDA.AsExtended:=Venda;
      DM.TBProdutosPRO_MARKUPCODIGO.Value:=Markup;
      DM.TBProdutosPRO_MARKUP.AsExtended:=IndiceMarkup;
      if Campo(Req,'PRO_ATUALIZATABELA')='N' then DM.TBProdutosPRO_ATUALIZATABELA.Value:='N' else DM.TBProdutosPRO_ATUALIZATABELA.Value:='S';
      for N:=1 to 6 do
      begin
        DM.TBProdutos.FieldByName('PRO_TABPRECO'+N.ToString).AsString:=Copy(San(Campo(Req,'PRO_TABPRECO'+N.ToString)),1,DM.TBProdutos.FieldByName('PRO_TABPRECO'+N.ToString).Size);
        DM.TBProdutos.FieldByName('PRO_MARGEM'+N.ToString).AsExtended:=MargensN[N];
        DM.TBProdutos.FieldByName('PRO_PRECO'+N.ToString).AsExtended:=PrecosN[N];
      end;
      DM.TBProdutosPRO_ATUALIZAR.Value:='S';
      DM.TBProdutosPRO_DTATUALIZACAO.Value:=Date;
      DM.TBProdutosPRO_HRATUALIZACAO.Value:=Time;
      DM.TBProdutosPRO_USUARIO.Value:=ApelidoUsuario(Req);
      DM.TBProdutos.Post;
    except
      DM.TBProdutos.Cancel;
      raise;
    end;
    Result:=RetornoOK(TJSONString.Create('Preços atualizados.'));
  except on ex:Exception do
    begin
      FormMain.Logar(PrefixLog+'(atzprecovenda) exception: '+ex.Message);
      Result:=RetornoErro(ex.Message);
    end;
  end;
end;
{$ENDREGION}

function AtzReajuste(DM: TDMFirenet; Req: THorseRequest): TJSONObject;
//FormProdutosPrecosReajustar: PERCENTUAL (negativo baixa), ESCOPO, GRUPO e FAMILIA. Preco de venda (os com preco), margem (os com
//custo e preco) e as tabelas 1 a 6 dos produtos com PRO_ATUALIZATABELA=S, como o Firenet.
var Filtro, Descricao: String; Percentual: Extended; Qtde: Integer;
begin
  try
    Percentual:=Numero(Req,'PERCENTUAL');
    Filtro:=Escopo(DM,Req,Descricao);
    FormMain.Logar(PrefixLog+'(atzreajuste) '+FloatToStr(Percentual)+'% '+Descricao+' por '+ApelidoUsuario(Req));
    Qtde:=0;
    Transacao(DM,procedure
    begin
      DM.Query1.Close;
      DM.Query1.SQL.Text:='update PRODUTOS set PRO_PRECOVENDA=((PRO_PRECOVENDA/100.00)*cast(:percentual as numeric(18,8)))+PRO_PRECOVENDA '+
                          'where PRO_PRECOVENDA<>0'+Filtro;
      DM.Query1.ParamByName('percentual').AsFMTBCD:=Percentual;
      ParamEscopo(DM.Query1,Req);
      DM.Query1.ExecSQL;
      Qtde:=DM.Query1.RowsAffected;
      DM.Query1.Close;
      DM.Query1.SQL.Text:='update PRODUTOS set PRO_MARGEM=cast(((PRO_PRECOVENDA-PRO_PRECOCUSTO)*100.00) as numeric(18,2)) / PRO_PRECOCUSTO '+
                          'where (PRO_PRECOCUSTO<>0 and PRO_PRECOCUSTO is not null) and (PRO_PRECOVENDA<>0 and PRO_PRECOVENDA is not null)'+Filtro;
      ParamEscopo(DM.Query1,Req);
      DM.Query1.ExecSQL;
      AtualizarProdutosTabPreco(DM);
    end);
    Result:=RetornoOK(TJSONString.Create('Reajuste OK ('+Qtde.ToString+' produto(s)).'));
  except on ex:Exception do
    begin
      FormMain.Logar(PrefixLog+'(atzreajuste) exception: '+ex.Message);
      Result:=RetornoErro(ex.Message);
    end;
  end;
end;

function AtzTabelaProduto(DM: TDMFirenet; Req: THorseRequest): TJSONObject;
//AtualizarTabelaDePrecos1Click: descricoes e margens 1 a 6 do produto pela tabela padrao. Os precos 1 a 6 tambem sao recalculados
//pelas margens novas (o Firenet so trocava as margens e os precos ficavam desatualizados).
var PRO_CODIGO, N: Integer;
begin
  try
    PRO_CODIGO:=SoNumeros(Campo(Req,'PRO_CODIGO'));
    if PRO_CODIGO=0 then raise Exception.Create('Nenhum produto selecionado.');
    AbrirTabPreco(DM);
    DM.TBProdutos.Close;
    DM.TBProdutos.ParamByName('codigo').AsInteger:=PRO_CODIGO;
    DM.TBProdutos.Open;
    if DM.TBProdutos.IsEmpty then raise Exception.Create('Produto não encontrado.');
    FormMain.Logar(PrefixLog+'(atztabelaproduto) '+PRO_CODIGO.ToString+' por '+ApelidoUsuario(Req));
    DM.TBProdutos.Edit;
    try
      for N:=1 to 6 do
      begin
        DM.TBProdutos.FieldByName('PRO_TABPRECO'+N.ToString).AsString:=DM.TBTabPreco.FieldByName('TAB_DESCRICAO'+N.ToString).AsString;
        DM.TBProdutos.FieldByName('PRO_MARGEM'+N.ToString).AsExtended:=DM.TBTabPreco.FieldByName('TAB_MARGEM'+N.ToString).AsExtended;
        DM.TBProdutos.FieldByName('PRO_PRECO'+N.ToString).AsExtended:=Decimais(DM.TBProdutosPRO_PRECOVENDA.AsExtended+
          ((DM.TBProdutosPRO_PRECOVENDA.AsExtended/100.00)*DM.TBTabPreco.FieldByName('TAB_MARGEM'+N.ToString).AsExtended),8);
      end;
      DM.TBProdutosPRO_DTATUALIZACAO.Value:=Date;
      DM.TBProdutosPRO_HRATUALIZACAO.Value:=Time;
      DM.TBProdutosPRO_USUARIO.Value:=ApelidoUsuario(Req);
      DM.TBProdutos.Post;
    except
      DM.TBProdutos.Cancel;
      raise;
    end;
    Result:=RetornoOK(TJSONString.Create('Preços atualizados.'));
  except on ex:Exception do
    begin
      FormMain.Logar(PrefixLog+'(atztabelaproduto) exception: '+ex.Message);
      Result:=RetornoErro(ex.Message);
    end;
  end;
end;

{$REGION 'Outros campos'}
function AtzOutrosCampos(DM: TDMFirenet; Req: THorseRequest): TJSONObject;
//FormProdutosAtualizar. Filtros: FAMILIA, GRUPO, MARCA, FORNECEDOR e TIPOITEM (TODOS = sem filtro). PREVIA=S devolve os produtos que
//serao alterados (FormProdutosAtualizarGrid). Sem PREVIA grava: CAMPOS = lista das chaves marcadas (ALIQCOFINS, ALIQICMS, ALIQICMSST,
//ALIQIPI, ALIQISS, ALIQPIS, BENEFICIO, CEST, CFOP, CLASSFISCAL (+ EXCECAO), COMPOEBASEICMS, COMPOEBASEICMSST, CSTCOFINS, CSTICMS, CSTIPI,
//CSTPIS, TIPOISS, TRIBUTO, UNIDADE), cada uma com o valor num campo de mesmo nome.
type
  TTipoCampo=(tcNumero, tcInteiro, tcTexto);
  TCampoAtz=record
    Chave, Coluna: String;
    Tipo: TTipoCampo;
  end;
const
  Lista: array[0..18] of TCampoAtz=(
    (Chave:'ALIQCOFINS';       Coluna:'PRO_ALIQCOFINS';       Tipo:tcNumero),
    (Chave:'ALIQICMS';         Coluna:'PRO_ALIQICMS';         Tipo:tcNumero),
    (Chave:'ALIQICMSST';       Coluna:'PRO_ALIQICMSST';       Tipo:tcNumero),
    (Chave:'ALIQIPI';          Coluna:'PRO_ALIQIPI';          Tipo:tcNumero),
    (Chave:'ALIQISS';          Coluna:'PRO_ALIQISS';          Tipo:tcNumero),
    (Chave:'ALIQPIS';          Coluna:'PRO_ALIQPIS';          Tipo:tcNumero),
    (Chave:'BENEFICIO';        Coluna:'PRO_BENEFICIO';        Tipo:tcTexto),
    (Chave:'CEST';             Coluna:'PRO_CEST';             Tipo:tcTexto),
    (Chave:'CFOP';             Coluna:'PRO_CFOP';             Tipo:tcInteiro),
    (Chave:'CLASSFISCAL';      Coluna:'PRO_CLASSFISCAL';      Tipo:tcTexto),
    (Chave:'COMPOEBASEICMS';   Coluna:'PRO_COMPOEBASEICMS';   Tipo:tcTexto),
    (Chave:'COMPOEBASEICMSST'; Coluna:'PRO_COMPOEBASEICMSST'; Tipo:tcTexto),
    (Chave:'CSTCOFINS';        Coluna:'PRO_CSTCOFINS';        Tipo:tcInteiro),
    (Chave:'CSTICMS';          Coluna:'PRO_CSTICMS';          Tipo:tcInteiro),
    (Chave:'CSTIPI';           Coluna:'PRO_CSTIPI';           Tipo:tcInteiro),
    (Chave:'CSTPIS';           Coluna:'PRO_CSTPIS';           Tipo:tcInteiro),
    (Chave:'TIPOISS';          Coluna:'PRO_TIPOISS';          Tipo:tcTexto),
    (Chave:'TRIBUTO';          Coluna:'PRO_TRIBUTO';          Tipo:tcTexto),
    (Chave:'UNIDADE';          Coluna:'PRO_UNIDADE';          Tipo:tcTexto));
var
  Where, Sets, Marcadas: String;
  C: TCampoAtz;
  Qtde: Integer;

  procedure ParamFiltros(Q: TFDQuery);
  begin
    if Q.FindParam('familia')<>nil then Q.ParamByName('familia').AsInteger:=SoNumeros(Campo(Req,'FAMILIA'));
    if Q.FindParam('grupo')<>nil then Q.ParamByName('grupo').AsInteger:=SoNumeros(Campo(Req,'GRUPO'));
    if Q.FindParam('marca')<>nil then Q.ParamByName('marca').AsInteger:=SoNumeros(Campo(Req,'MARCA'));
    if Q.FindParam('fornecedor')<>nil then Q.ParamByName('fornecedor').AsInteger:=SoNumeros(Campo(Req,'FORNECEDOR'));
    if Q.FindParam('tipoitem')<>nil then Q.ParamByName('tipoitem').AsString:=Campo(Req,'TIPOITEM');
  end;

  function Marcado(const Chave: String): Boolean;
  begin
    Result:=Pos(','+Chave+',',','+Marcadas+',')>0;
  end;

begin
  try
    Where:='';
    if SoNumeros(Campo(Req,'FAMILIA'))<>0 then Where:=Where+' and PRO_FAMILIA=:familia';
    if SoNumeros(Campo(Req,'GRUPO'))<>0 then Where:=Where+' and PRO_GRUPO=:grupo';
    if SoNumeros(Campo(Req,'MARCA'))<>0 then Where:=Where+' and PRO_MARCA=:marca';
    if SoNumeros(Campo(Req,'FORNECEDOR'))<>0 then Where:=Where+' and PRO_FORNECEDOR=:fornecedor';
    if (Campo(Req,'TIPOITEM')<>'') and (UpperCase(Campo(Req,'TIPOITEM'))<>'TODOS') then Where:=Where+' and PRO_TIPOITEM=:tipoitem';

    if Campo(Req,'PREVIA')='S' then
    begin
      DM.Query1.Close;
      DM.Query1.SQL.Text:='select PRO_CODIGO, PRO_NOME from PRODUTOS where 1=1'+Where+' order by PRO_NOME';
      ParamFiltros(DM.Query1);
      DM.Query1.Open;
      Result:=RetornoOK(DM.Query1.ToJSONArray);
      DM.Query1.Close;
      Exit;
    end;

    Marcadas:=StringReplace(UpperCase(Campo(Req,'CAMPOS')),' ','',[rfReplaceAll]);
    Sets:='';
    for C in Lista do
    if Marcado(C.Chave) then
    begin
      if Campo(Req,C.Chave)='' then
      raise Exception.Create('Você selecionou campos mas não informou um valor para eles. Confira os campos informados.');
      if Sets<>'' then Sets:=Sets+', ';
      Sets:=Sets+C.Coluna+'=:'+C.Chave;
      if C.Chave='CLASSFISCAL' then Sets:=Sets+', PRO_EXCECAO=:EXCECAO';
    end;
    if Sets='' then
    raise Exception.Create('Você deve selecionar os campos que quer atualizar.');

    FormMain.Logar(PrefixLog+'(atzoutroscampos) '+Marcadas+' por '+ApelidoUsuario(Req));
    DM.Query1.Close;
    DM.Query1.SQL.Text:='update PRODUTOS set '+Sets+' where 1=1'+Where;
    for C in Lista do
    if Marcado(C.Chave) then
    case C.Tipo of
      tcNumero:  DM.Query1.ParamByName(C.Chave).AsFMTBCD:=Numero(Req,C.Chave);
      tcInteiro: DM.Query1.ParamByName(C.Chave).AsInteger:=SoNumeros(Campo(Req,C.Chave));
      tcTexto:   DM.Query1.ParamByName(C.Chave).AsString:=UpperCase(Campo(Req,C.Chave));
    end;
    if Marcado('CLASSFISCAL') then DM.Query1.ParamByName('EXCECAO').AsInteger:=SoNumeros(Campo(Req,'EXCECAO'));
    ParamFiltros(DM.Query1);
    DM.Query1.ExecSQL;
    Qtde:=DM.Query1.RowsAffected;
    Result:=RetornoOK(TJSONString.Create('Alterações efetuadas ('+Qtde.ToString+' produto(s)).'));
  except on ex:Exception do
    begin
      FormMain.Logar(PrefixLog+'(atzoutroscampos) exception: '+ex.Message);
      Result:=RetornoErro(ex.Message);
    end;
  end;
end;
{$ENDREGION}

function AtzRecalcMargem(DM: TDMFirenet; Req: THorseRequest): TJSONObject;
//RecalcularCampoMargem1Click: margem de todos os produtos com custo e preco de venda.
begin
  try
    FormMain.Logar(PrefixLog+'(atzrecalcmargem) por '+ApelidoUsuario(Req));
    Executar(DM,'update PRODUTOS set PRO_MARGEM=cast(((PRO_PRECOVENDA-PRO_PRECOCUSTO)*100.00) as numeric(18,2)) / PRO_PRECOCUSTO where '+
      '(PRO_PRECOCUSTO<>0 and PRO_PRECOCUSTO is not null) and (PRO_PRECOVENDA<>0 and PRO_PRECOVENDA is not null)');
    Result:=RetornoOK(TJSONString.Create('Recálculo OK ('+DM.Query1.RowsAffected.ToString+' produto(s)).'));
  except on ex:Exception do
    begin
      FormMain.Logar(PrefixLog+'(atzrecalcmargem) exception: '+ex.Message);
      Result:=RetornoErro(ex.Message);
    end;
  end;
end;

function AtzTabelaPrecos(DM: TDMFirenet; Req: THorseRequest): TJSONObject;
//FormProdutosTabPreco (AtualizarProdutos1Click): TABELAS = as tabelas marcadas (1 a 6). Margem, descricao e preco de cada uma pela
//tabela padrao, nos produtos com PRO_ATUALIZATABELA=S.
var
  Sets, Tabelas: String;
  N: Integer;
begin
  try
    Tabelas:=','+StringReplace(Campo(Req,'TABELAS'),' ','',[rfReplaceAll])+',';
    AbrirTabPreco(DM);
    Sets:='';
    for N:=1 to 6 do
    if Pos(','+N.ToString+',',Tabelas)>0 then
    begin
      if Sets<>'' then Sets:=Sets+', ';
      Sets:=Sets+'PRO_MARGEM'+N.ToString+'=:margem'+N.ToString+', PRO_TABPRECO'+N.ToString+'=:desc'+N.ToString+', '+
        'PRO_PRECO'+N.ToString+'=cast(PRO_PRECOVENDA+((PRO_PRECOVENDA/100.00)*cast(:margem'+N.ToString+' as numeric(18,8))) as numeric(18,8))';
    end;
    if Sets='' then
    raise Exception.Create('Marque as tabelas que serão atualizadas.');
    FormMain.Logar(PrefixLog+'(atztabelaprecos) '+Tabelas+' por '+ApelidoUsuario(Req));
    DM.Query1.Close;
    DM.Query1.SQL.Text:='update PRODUTOS set '+Sets+' where PRO_ATUALIZATABELA=''S''';
    for N:=1 to 6 do
    if Pos(','+N.ToString+',',Tabelas)>0 then
    begin
      DM.Query1.ParamByName('margem'+N.ToString).AsFMTBCD:=DM.TBTabPreco.FieldByName('TAB_MARGEM'+N.ToString).AsExtended;
      DM.Query1.ParamByName('desc'+N.ToString).AsString:=DM.TBTabPreco.FieldByName('TAB_DESCRICAO'+N.ToString).AsString;
    end;
    DM.Query1.ExecSQL;
    Result:=RetornoOK(TJSONString.Create('Preços atualizados ('+DM.Query1.RowsAffected.ToString+' produto(s)).'));
  except on ex:Exception do
    begin
      FormMain.Logar(PrefixLog+'(atztabelaprecos) exception: '+ex.Message);
      Result:=RetornoErro(ex.Message);
    end;
  end;
end;

end.
