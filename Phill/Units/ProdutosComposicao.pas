//Atualizacoes:
//2026.12.08 - Criada: menu Composicao do FormProdutos do Firenet (FormProdutosComp e FormProdutosCompTree), ops composicao* de firenet/produtos.
unit ProdutosComposicao;

//##############################################################################
// Menu Composicao do FormProdutos do Firenet:                                //
//   compostotransformar   TransformarEmProdutoComposto1Click (barra produto  //
//                         usado como produto real de outro).                 //
//   simplestransformar    TransformarEmProdutoSimples1Click (apaga a         //
//                         composicao e zera o PRO_PRECOCUSTOCOMP).           //
//   composicao (livre)    o FormProdutosComp: o produto e os itens.          //
//   composicaoinserir     DBEdit5Exit + Post: mesmo produto, item repetido e //
//   composicaoatualizar   composicao circular sao barrados. Na edicao o      //
//   composicaoexcluir     componente nao muda (AfterEdit do Firenet).        //
//                         Depois de cada mudanca o custo da composicao do    //
//                         produto e recalculado (no Firenet era ao fechar).  //
//   composicaoordenar     SugerirOrdenacao1Click (PRC_ORDEM pelo nome).      //
//   composicaoprecovenda  PrecoDeVendaDaComposicao1Click (livre):            //
//                         CalcularPrecoVendaComposto do FuncoesFirenet.      //
//   composicaocusto       AtualizarCustoComposicao1Click.                    //
//   composicaoaplicarcusto a pergunta do AlterarComposicaoDoProduto1Click:   //
//                         PRO_PRECOCUSTO = custo da composicao e a margem    //
//                         recalculada.                                       //
//   composicaoarvore      FormProdutosCompTree (livre): a arvore em lista,   //
//                         com NIVEL e o PRC_CODIGO de cada linha.            //
//   composicaobaixar      DBText9DblClick: alterna o PRC_BAIXAR. O Firenet   //
//                         alterava o componente em TODAS as composicoes      //
//                         (where PRC_PRODUTOCOMP=...); aqui so a linha.      //
// Gravacao da composicao pela TBProdutosComp (sem eventos: o AfterInsert e o //
// BeforePost do DataMod do Firenet estao aqui).                              //
//##############################################################################

interface

uses System.SysUtils, System.JSON, Horse, DataModFirenet;

function Composicao(DM: TDMFirenet; Req: THorseRequest; const Operacao: String): TJSONObject;

implementation
uses System.Classes, System.Math, System.Generics.Collections, Data.DB, FireDAC.Comp.Client, DataSet.Serialize, Main, Funcoes, ProdutosAtualizar;

const
  PrefixLog='PRODUTOS.COMPOSICAO: ';
  NivelMaximo=30; //composicao dentro de composicao: mais que isso e composicao circular.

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

function Inteiro(Req: THorseRequest; const Nome: String): Integer;
begin
  Result:=SoNumeros(Req.ContentFields.Field(Nome).AsString);
end;

function Quantidade(Req: THorseRequest): Extended;
//numero com ponto ou virgula decimal (o Angus manda com ponto).
var FS: TFormatSettings; Texto: String;
begin
  Texto:=StringReplace(Trim(Req.ContentFields.Field('PRC_QUANTIDADE').AsString),',','.',[rfReplaceAll]);
  FS:=TFormatSettings.Create;
  FS.DecimalSeparator:='.';
  FS.ThousandSeparator:=#0;
  if not TryStrToFloat(Texto,Result,FS) then
  raise Exception.Create('Quantidade inválida.');
  if Result<=0 then
  raise Exception.Create('A quantidade deve ser maior que zero.');
end;

function Baixar(Req: THorseRequest): String;
begin
  Result:=UpperCase(Trim(Req.ContentFields.Field('PRC_BAIXAR').AsString));
  if Result='' then Result:='S';
  if (Result<>'S') and (Result<>'N') then
  raise Exception.Create('Campo Baixar inválido (S ou N).');
end;

procedure LerProduto(DM: TDMFirenet; Produto: Integer; out Nome, Composto: String);
begin
  if Produto=0 then raise Exception.Create('Nenhum produto selecionado.');
  DM.Query1.Close;
  DM.Query1.SQL.Text:='select PRO_NOME, PRO_COMPOSTO from PRODUTOS where PRO_CODIGO=:codigo';
  DM.Query1.ParamByName('codigo').AsInteger:=Produto;
  DM.Query1.Open;
  if DM.Query1.IsEmpty then raise Exception.Create('Produto '+Produto.ToString+' não encontrado.');
  Nome:=DM.Query1.FieldByName('PRO_NOME').AsString;
  Composto:=DM.Query1.FieldByName('PRO_COMPOSTO').AsString;
  DM.Query1.Close;
end;

procedure ExigirComposto(DM: TDMFirenet; Produto: Integer);
var Nome, Composto: String;
begin
  LerProduto(DM,Produto,Nome,Composto);
  if Composto<>'S' then raise Exception.Create('Este produto não é composto.');
end;

procedure Executar(DM: TDMFirenet; const SQL: String; Produto: Integer; const Apelido: String);
//update no PRODUTOS do produto, com a auditoria (o Firenet nao gravava a auditoria nesses updates).
begin
  DM.Query1.Close;
  DM.Query1.SQL.Text:=SQL;
  DM.Query1.ParamByName('codigo').AsInteger:=Produto;
  if DM.Query1.FindParam('usuario')<>nil then
  begin
    DM.Query1.ParamByName('data').AsDate:=Date;
    DM.Query1.ParamByName('hora').AsTime:=Time;
    DM.Query1.ParamByName('usuario').AsString:=Apelido;
  end;
  DM.Query1.ExecSQL;
end;

const
  Auditoria=', PRO_DTATUALIZACAO=:data, PRO_HRATUALIZACAO=:hora, PRO_USUARIO=:usuario';

function ContemProduto(DM: TDMFirenet; Raiz, Procurado, Nivel: Integer): Boolean;
//JaExisteNaComposicaoDoComposto do FormProdutosComp: o Procurado esta em algum nivel da composicao da Raiz?
var
  Q: TFDQuery;
  Compostos: TArray<Integer>;
  C: Integer;
begin
  Result:=False;
  if Nivel>NivelMaximo then Exit(True); //composicao circular ja existente: trata como contido.
  Compostos:=[];
  Q:=TFDQuery.Create(nil);
  try
    Q.Connection:=DM.FDConnection1;
    Q.SQL.Text:='select PRC_PRODUTOCOMP, PRO_COMPOSTO from PRODUTOSCOMP left join PRODUTOS on PRC_PRODUTOCOMP=PRO_CODIGO where PRC_PRODUTO=:produto';
    Q.ParamByName('produto').AsInteger:=Raiz;
    Q.Open;
    while not Q.Eof do
    begin
      if Q.FieldByName('PRC_PRODUTOCOMP').AsInteger=Procurado then Exit(True);
      if Q.FieldByName('PRO_COMPOSTO').AsString='S' then Compostos:=Compostos+[Q.FieldByName('PRC_PRODUTOCOMP').AsInteger];
      Q.Next;
    end;
  finally
    Q.Free;
  end;
  for C in Compostos do
  if ContemProduto(DM,C,Procurado,Nivel+1) then Exit(True);
end;

function PrecoVendaComposto(DM: TDMFirenet; Produto, Nivel: Integer): Extended;
//CalcularPrecoVendaComposto do FuncoesFirenet: soma o preco de venda dos componentes (o composto dentro, recursivo).
var
  Q: TFDQuery;
  Compostos: TArray<TPair<Integer,Extended>>;
  P: TPair<Integer,Extended>;
begin
  if Nivel>NivelMaximo then
  raise Exception.Create('A composição do produto '+Produto.ToString+' é circular (um produto dentro dele mesmo).');
  Result:=0;
  Compostos:=[];
  Q:=TFDQuery.Create(nil);
  try
    Q.Connection:=DM.FDConnection1;
    Q.SQL.Text:='select C.PRC_PRODUTOCOMP, C.PRC_QUANTIDADE, P.PRO_COMPOSTO, P.PRO_PRECOVENDA from PRODUTOSCOMP C '+
                'left join PRODUTOS P on C.PRC_PRODUTOCOMP=P.PRO_CODIGO where C.PRC_PRODUTO=:codigo';
    Q.ParamByName('codigo').AsInteger:=Produto;
    Q.Open;
    while not Q.Eof do
    begin
      if Q.FieldByName('PRO_COMPOSTO').AsString='S' then
      Compostos:=Compostos+[TPair<Integer,Extended>.Create(Q.FieldByName('PRC_PRODUTOCOMP').AsInteger,Q.FieldByName('PRC_QUANTIDADE').AsExtended)] else
      Result:=Result+(Q.FieldByName('PRO_PRECOVENDA').AsExtended*Q.FieldByName('PRC_QUANTIDADE').AsExtended);
      Q.Next;
    end;
  finally
    Q.Free;
  end;
  for P in Compostos do
  Result:=Result+(PrecoVendaComposto(DM,P.Key,Nivel+1)*P.Value);
end;

procedure MontarArvore(DM: TDMFirenet; Produto, Nivel: Integer; Lista: TJSONArray);
//MontarArvoreComposicao do FormProdutosCompTree: cada linha com o nivel, na ordem da arvore (pai antes dos filhos).
var
  Q: TFDQuery;
  Item: TJSONObject;
  Filhos: TArray<TPair<Integer,TJSONObject>>;
  I: Integer;
begin
  if Nivel>NivelMaximo then
  raise Exception.Create('A composição do produto '+Produto.ToString+' é circular (um produto dentro dele mesmo).');
  Filhos:=[];
  Q:=TFDQuery.Create(nil);
  try
    Q.Connection:=DM.FDConnection1;
    Q.SQL.Text:='select PRC_CODIGO, PRC_BAIXAR, PRC_PRODUTO, PRC_PRODUTOCOMP, PRC_QUANTIDADE, PRO_NOME, PRO_COMPOSTO, PRO_UNIDADE, '+
                'PRO_PRECOCUSTO, PRO_PRECOCUSTOCOMP from PRODUTOSCOMP '+
                'left join PRODUTOS on PRC_PRODUTOCOMP=PRO_CODIGO where PRC_PRODUTO=:codigo order by PRO_NOME';
    Q.ParamByName('codigo').AsInteger:=Produto;
    Q.Open;
    while not Q.Eof do
    begin
      Item:=TJSONObject.Create;
      Item.AddPair('NIVEL',TJSONNumber.Create(Nivel));
      Item.AddPair('PRC_CODIGO',TJSONNumber.Create(Q.FieldByName('PRC_CODIGO').AsInteger));
      Item.AddPair('PRC_PRODUTO',TJSONNumber.Create(Q.FieldByName('PRC_PRODUTO').AsInteger));
      Item.AddPair('PRO_CODIGO',TJSONNumber.Create(Q.FieldByName('PRC_PRODUTOCOMP').AsInteger));
      Item.AddPair('PRO_NOME',Q.FieldByName('PRO_NOME').AsString);
      Item.AddPair('PRO_UNIDADE',Q.FieldByName('PRO_UNIDADE').AsString);
      Item.AddPair('QUANTIDADE',TJSONNumber.Create(Q.FieldByName('PRC_QUANTIDADE').AsExtended));
      Item.AddPair('PRO_COMPOSTO',Q.FieldByName('PRO_COMPOSTO').AsString);
      Item.AddPair('PRO_PRECOCUSTO',TJSONNumber.Create(Q.FieldByName('PRO_PRECOCUSTO').AsExtended));
      Item.AddPair('PRO_PRECOCUSTOCOMP',TJSONNumber.Create(Q.FieldByName('PRO_PRECOCUSTOCOMP').AsExtended));
      Item.AddPair('CUSTOTOTAL',TJSONNumber.Create(Q.FieldByName('PRC_QUANTIDADE').AsExtended*Q.FieldByName('PRO_PRECOCUSTO').AsExtended));
      Item.AddPair('PRC_BAIXAR',Q.FieldByName('PRC_BAIXAR').AsString);
      Filhos:=Filhos+[TPair<Integer,TJSONObject>.Create(IfThen(Q.FieldByName('PRO_COMPOSTO').AsString='S',Q.FieldByName('PRC_PRODUTOCOMP').AsInteger,0),Item)];
      Q.Next;
    end;
  finally
    Q.Free;
  end;
  for I:=0 to High(Filhos) do
  begin
    Lista.AddElement(Filhos[I].Value);
    if Filhos[I].Key<>0 then MontarArvore(DM,Filhos[I].Key,Nivel+1,Lista);
  end;
end;

function DadosProduto(DM: TDMFirenet; Produto: Integer): TJSONObject;
begin
  DM.Query1.Close;
  DM.Query1.SQL.Text:='select PRO_CODIGO, PRO_NOME, PRO_UNIDADE, PRO_COMPOSTO, PRO_PRECOCUSTO, PRO_PRECOCUSTOCOMP, PRO_PRECOVENDA, PRO_MARGEM '+
                      'from PRODUTOS where PRO_CODIGO=:codigo';
  DM.Query1.ParamByName('codigo').AsInteger:=Produto;
  DM.Query1.Open;
  if DM.Query1.IsEmpty then raise Exception.Create('Produto '+Produto.ToString+' não encontrado.');
  Result:=DM.Query1.ToJSONObject;
  DM.Query1.Close;
end;

function Resposta(DM: TDMFirenet; Produto: Integer; const Aviso: String = ''): TJSONObject;
//o FormProdutosComp: PRODUTO (com o custo da composicao) e ITENS (TBProdutosComp; PRO_PRECOCUSTOCOMP da linha = quantidade * custo).
var Dados: TJSONObject;
begin
  Dados:=TJSONObject.Create;
  try
    Dados.AddPair('PRODUTO',DadosProduto(DM,Produto));
    DM.TBProdutosComp.Close;
    DM.TBProdutosComp.ParamByName('PRO_CODIGO').AsInteger:=Produto;
    DM.TBProdutosComp.Open;
    Dados.AddPair('ITENS',DM.TBProdutosComp.ToJSONArray);
    DM.TBProdutosComp.Close;
  except
    Dados.Free;
    raise;
  end;
  Result:=TJSONObject.Create;
  Result.AddPair('erro','N');
  Result.AddPair('msg',Dados);
  if Aviso<>'' then Result.AddPair('aviso',Aviso);
end;

procedure ConferirComponente(DM: TDMFirenet; Produto, Componente: Integer);
//DBEdit5Exit do FormProdutosComp.
var Nome, Composto, NomeProduto, CompostoProduto: String;
begin
  if Componente=0 then raise Exception.Create('Informe o produto da composição.');
  if Componente=Produto then
  raise Exception.Create('Não é possível colocar o mesmo produto dentro de sua composição.');
  LerProduto(DM,Componente,Nome,Composto);

  DM.Query1.Close;
  DM.Query1.SQL.Text:='select first 1 PRC_CODIGO from PRODUTOSCOMP where PRC_PRODUTO=:produto and PRC_PRODUTOCOMP=:produtocomp';
  DM.Query1.ParamByName('produto').AsInteger:=Produto;
  DM.Query1.ParamByName('produtocomp').AsInteger:=Componente;
  DM.Query1.Open;
  if not DM.Query1.IsEmpty then
  raise Exception.Create('Já existe este produto nesta composição.');
  DM.Query1.Close;

  //link circular.
  if (Composto='S') and ContemProduto(DM,Componente,Produto,0) then
  begin
    LerProduto(DM,Produto,NomeProduto,CompostoProduto);
    raise Exception.Create('O produto '+NomeProduto+' também está contido no produto '+Nome+'. '+
      'Não é permitido compor um produto com um produto que já está compondo o mesmo produto.');
  end;
end;

procedure AbrirComposicao(DM: TDMFirenet; Produto, PRC_CODIGO: Integer);
begin
  DM.TBProdutosComp.Close;
  DM.TBProdutosComp.ParamByName('PRO_CODIGO').AsInteger:=Produto;
  DM.TBProdutosComp.Open;
  if not DM.TBProdutosComp.Locate('PRC_CODIGO',PRC_CODIGO,[]) then
  raise Exception.Create('Item não encontrado na composição deste produto.');
end;

function Composicao(DM: TDMFirenet; Req: THorseRequest; const Operacao: String): TJSONObject;
var
  Produto, Componente, PRC_CODIGO, Qtde: Integer;
  Apelido, Nome, Composto: String;
  Custo, Venda, Margem: Extended;
  Dados: TJSONObject;
  Lista: TJSONArray;
begin
  try
    Produto:=Inteiro(Req,'PRO_CODIGO');
    Apelido:=ApelidoUsuario(Req);
    FormMain.Logar(PrefixLog+'('+Operacao+') produto '+Produto.ToString+' por '+Apelido);

    if Operacao='composicao' then
    begin
      ExigirComposto(DM,Produto);
      Result:=Resposta(DM,Produto);
    end else

    if Operacao='compostotransformar' then
    begin
      LerProduto(DM,Produto,Nome,Composto);
      if Composto='S' then raise Exception.Create('O produto selecionado já é um produto composto.');
      DM.Query1.Close;
      DM.Query1.SQL.Text:='select count(*) as QTDE from PRODUTOS where PRO_PRODUTOREAL=:produto';
      DM.Query1.ParamByName('produto').AsInteger:=Produto;
      DM.Query1.Open;
      Qtde:=DM.Query1.FieldByName('QTDE').AsInteger;
      DM.Query1.Close;
      if Qtde>0 then
      raise Exception.Create('Existem produtos que referenciam este produto como produto real. Não é permitido utilizar produtos compostos '+
        'como produto real. Verifique o relatório "Produtos vs Produtos Reais".');
      Executar(DM,'update PRODUTOS set PRO_COMPOSTO=''S'''+Auditoria+' where PRO_CODIGO=:codigo',Produto,Apelido);
      Result:=Resposta(DM,Produto,'O produto selecionado foi alterado para composto.');
    end else

    if Operacao='simplestransformar' then
    begin
      LerProduto(DM,Produto,Nome,Composto);
      if Composto<>'S' then raise Exception.Create('O produto selecionado já é um produto simples.');
      if DM.TRQuery1.Active then DM.TRQuery1.Commit;
      DM.TRQuery1.StartTransaction;
      try
        //elimina a composicao do produto e o altera para simples, com o custo composicao zerado.
        Executar(DM,'delete from PRODUTOSCOMP where PRC_PRODUTO=:codigo',Produto,Apelido);
        Executar(DM,'update PRODUTOS set PRO_COMPOSTO=''N'', PRO_PRECOCUSTOCOMP=0'+Auditoria+' where PRO_CODIGO=:codigo',Produto,Apelido);
        DM.TRQuery1.Commit;
      except
        DM.TRQuery1.Rollback;
        raise;
      end;
      Result:=TJSONObject.Create;
      Result.AddPair('erro','N');
      Result.AddPair('msg',DadosProduto(DM,Produto));
      Result.AddPair('aviso','O produto selecionado foi alterado para simples.');
    end else

    if Operacao='composicaoinserir' then
    begin
      ExigirComposto(DM,Produto);
      Componente:=Inteiro(Req,'PRC_PRODUTOCOMP');
      ConferirComponente(DM,Produto,Componente);
      DM.TBProdutosComp.Close;
      DM.TBProdutosComp.ParamByName('PRO_CODIGO').AsInteger:=Produto;
      DM.TBProdutosComp.Open;
      DM.TBProdutosComp.Insert;
      try
        //AfterInsert e BeforePost da TBProdutosComp do Firenet.
        DM.TBProdutosCompPRC_PRODUTO.Value:=Produto;
        DM.TBProdutosCompPRC_PRODUTOCOMP.Value:=Componente;
        DM.TBProdutosCompPRC_QUANTIDADE.AsExtended:=Quantidade(Req);
        DM.TBProdutosCompPRC_BAIXAR.Value:=Baixar(Req);
        if Inteiro(Req,'PRC_ORDEM')<>0 then DM.TBProdutosCompPRC_ORDEM.Value:=Inteiro(Req,'PRC_ORDEM');
        DM.TBProdutosCompPRC_DTCADASTRO.Value:=Date;
        DM.TBProdutosCompPRC_HRCADASTRO.Value:=Time;
        DM.TBProdutosCompPRC_DTATUALIZACAO.Value:=Date;
        DM.TBProdutosCompPRC_HRATUALIZACAO.Value:=Time;
        DM.TBProdutosCompPRC_USUARIO.Value:=Apelido;
        DM.TBProdutosComp.Post;
      except
        DM.TBProdutosComp.Cancel;
        raise;
      end;
      DM.TBProdutosComp.Close;
      AtualizarCustoComposicaoProduto(DM,Produto);
      Result:=Resposta(DM,Produto);
    end else

    if Operacao='composicaoatualizar' then
    begin
      ExigirComposto(DM,Produto);
      PRC_CODIGO:=Inteiro(Req,'PRC_CODIGO');
      AbrirComposicao(DM,Produto,PRC_CODIGO);
      DM.TBProdutosComp.Edit;
      try
        //o componente nao muda na edicao (AfterEdit do Firenet desabilita o campo).
        DM.TBProdutosCompPRC_QUANTIDADE.AsExtended:=Quantidade(Req);
        DM.TBProdutosCompPRC_BAIXAR.Value:=Baixar(Req);
        if Inteiro(Req,'PRC_ORDEM')<>0 then DM.TBProdutosCompPRC_ORDEM.Value:=Inteiro(Req,'PRC_ORDEM') else DM.TBProdutosCompPRC_ORDEM.Clear;
        DM.TBProdutosCompPRC_DTATUALIZACAO.Value:=Date;
        DM.TBProdutosCompPRC_HRATUALIZACAO.Value:=Time;
        DM.TBProdutosCompPRC_USUARIO.Value:=Apelido;
        DM.TBProdutosComp.Post;
      except
        DM.TBProdutosComp.Cancel;
        raise;
      end;
      DM.TBProdutosComp.Close;
      AtualizarCustoComposicaoProduto(DM,Produto);
      Result:=Resposta(DM,Produto);
    end else

    if Operacao='composicaoexcluir' then
    begin
      PRC_CODIGO:=Inteiro(Req,'PRC_CODIGO');
      AbrirComposicao(DM,Produto,PRC_CODIGO);
      DM.TBProdutosComp.Delete;
      DM.TBProdutosComp.Close;
      AtualizarCustoComposicaoProduto(DM,Produto);
      Result:=Resposta(DM,Produto);
    end else

    if Operacao='composicaoordenar' then
    begin
      ExigirComposto(DM,Produto);
      DM.Query1.Close;
      DM.Query1.SQL.Text:=
        'merge into PRODUTOSCOMP PRODUTOSCOMP_DESTINO '+
        'using ( '+
        '  select PRC.RDB$DB_KEY as DB_KEY, PRC.PRC_CODIGO, PRC.PRC_PRODUTO, '+
        '    row_number() over(partition by PRC.PRC_PRODUTO order by PRO.PRO_NOME) as SEQ '+
        '  from PRODUTOSCOMP PRC left join PRODUTOS PRO on PRC.PRC_PRODUTOCOMP=PRO.PRO_CODIGO where PRC.PRC_PRODUTO=:codigo order by PRO.PRO_NOME) PRODUTOSCOMP_ORIGEM '+
        'on PRODUTOSCOMP_DESTINO.RDB$DB_KEY = PRODUTOSCOMP_ORIGEM.DB_KEY '+
        'when matched then update set PRODUTOSCOMP_DESTINO.PRC_ORDEM = PRODUTOSCOMP_ORIGEM.SEQ';
      DM.Query1.ParamByName('codigo').AsInteger:=Produto;
      DM.Query1.ExecSQL;
      Result:=Resposta(DM,Produto);
    end else

    if Operacao='composicaoprecovenda' then
    begin
      ExigirComposto(DM,Produto);
      Venda:=PrecoVendaComposto(DM,Produto,0);
      Dados:=TJSONObject.Create;
      Dados.AddPair('PRECOVENDA',TJSONNumber.Create(Venda));
      Result:=TJSONObject.Create;
      Result.AddPair('erro','N');
      Result.AddPair('msg',Dados);
    end else

    if Operacao='composicaocusto' then
    begin
      ExigirComposto(DM,Produto);
      AtualizarCustoComposicaoProduto(DM,Produto);
      Result:=Resposta(DM,Produto,'Custo da composição atualizado.');
    end else

    if Operacao='composicaoaplicarcusto' then
    begin
      ExigirComposto(DM,Produto);
      Custo:=AtualizarCustoComposicaoProduto(DM,Produto);
      if Custo<=0 then
      raise Exception.Create('O custo da composição está zerado: o preço de custo não foi alterado.');
      DM.Query1.Close;
      DM.Query1.SQL.Text:='select PRO_PRECOVENDA from PRODUTOS where PRO_CODIGO=:codigo';
      DM.Query1.ParamByName('codigo').AsInteger:=Produto;
      DM.Query1.Open;
      Venda:=DM.Query1.FieldByName('PRO_PRECOVENDA').AsExtended;
      DM.Query1.Close;
      Margem:=RoundTo(((Venda*100.00)/Custo)-100,-8); //recalcula a margem, pois o preco de custo alterou.
      DM.Query1.SQL.Text:='update PRODUTOS set PRO_PRECOCUSTO=:precocusto, PRO_MARGEM=:margem'+Auditoria+' where PRO_CODIGO=:codigo';
      DM.Query1.ParamByName('precocusto').AsFMTBCD:=Custo;
      DM.Query1.ParamByName('margem').AsFMTBCD:=Margem;
      DM.Query1.ParamByName('codigo').AsInteger:=Produto;
      DM.Query1.ParamByName('data').AsDate:=Date;
      DM.Query1.ParamByName('hora').AsTime:=Time;
      DM.Query1.ParamByName('usuario').AsString:=Apelido;
      DM.Query1.ExecSQL;
      Result:=Resposta(DM,Produto,'Preço de custo atualizado conforme o custo da composição.');
    end else

    if Operacao='composicaoarvore' then
    begin
      ExigirComposto(DM,Produto);
      Lista:=TJSONArray.Create;
      try
        MontarArvore(DM,Produto,1,Lista);
      except
        Lista.Free;
        raise;
      end;
      Dados:=TJSONObject.Create;
      Dados.AddPair('PRODUTO',DadosProduto(DM,Produto));
      Dados.AddPair('ITENS',Lista);
      Result:=TJSONObject.Create;
      Result.AddPair('erro','N');
      Result.AddPair('msg',Dados);
    end else

    if Operacao='composicaobaixar' then
    begin
      PRC_CODIGO:=Inteiro(Req,'PRC_CODIGO');
      DM.Query1.Close;
      DM.Query1.SQL.Text:='update PRODUTOSCOMP set PRC_BAIXAR=iif(PRC_BAIXAR=''S'',''N'',''S''), '+
                          'PRC_DTATUALIZACAO=:data, PRC_HRATUALIZACAO=:hora, PRC_USUARIO=:usuario where PRC_CODIGO=:codigo';
      DM.Query1.ParamByName('codigo').AsInteger:=PRC_CODIGO;
      DM.Query1.ParamByName('data').AsDate:=Date;
      DM.Query1.ParamByName('hora').AsTime:=Time;
      DM.Query1.ParamByName('usuario').AsString:=Apelido;
      DM.Query1.ExecSQL;
      if DM.Query1.RowsAffected=0 then raise Exception.Create('Item da composição não encontrado.');
      Result:=TJSONObject.Create;
      Result.AddPair('erro','N');
      Result.AddPair('msg','Campo Baixar alterado.');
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
