//Atualizacoes:
//2026.12.11 - Criada: o que a NFC-e faz depois de autorizada ou emitida off-line (FormNfceFuncoes do Firenet: RealizarBaixaEstoque,
//             RealizarContasReceber e SincronizarPedidoDeVenda, e o EliminarCondicoesPagamentoNaoUtilizadas do FormNfcePagamento),
//             tudo numa transacao so.
unit NfceFinalizacao;

//##############################################################################
// Trocas em relacao ao Firenet:                                              //
// - os eventos da TBEstoque e da TBReceber do Firenet estao aqui (como no    //
//   NfeFinalizacao); GerarFluxoCaixa -> LancarFluxoCaixa do FuncoesFirenet;  //
// - contas a receber: cada forma de pagamento gera as parcelas do VALOR DELA //
//   (NCP_VALOR; no dinheiro, menos o troco). O Firenet usava o total do      //
//   cupom em cada forma, e um cupom pago com duas formas gerava o dobro;     //
// - o pedido (DAV) e sincronizado pelos campos de mesmo nome (VED_x = NFC_x  //
//   e VEI_x = NCI_x), como a lista fixa do Firenet;                          //
// - tudo numa transacao so: um erro desfaz estoque, financeiro e pedido.     //
//##############################################################################

interface

uses System.SysUtils, System.Classes, DataModFirenet;

//nota atual da TBNfce. Finalizar=True grava NFC_STATUS='F' (autorizada); a emitida off-line fica em aberto com NFC_CONTINGENCIA='S'
//ate ser transmitida (como no Firenet). VendedorCaixa: vendedor do fluxo de caixa (o do usuario ou o da nota).
procedure ConcluirNfce(DM: TDMFirenet; const Apelido: String; VendedorCaixa: Integer; Finalizar: Boolean; Log: TStrings);

implementation
uses System.DateUtils, System.StrUtils, Data.DB, FireDAC.Stan.Intf, FireDAC.Stan.Option, FireDAC.Comp.Client,
     Funcoes, FuncoesFirenet, NfeFinalizacao, NfceComum;

function Alinhar(const Texto: String; Tamanho: Integer; Direita: Boolean = False; Preenche: Char = ' '): String;
begin
  Result:=Copy(Texto,1,Tamanho);
  while Length(Result)<Tamanho do
    if Direita then Result:=Preenche+Result else Result:=Result+Preenche;
end;

//###### ESTOQUE #######

procedure MovimentarEstoque(DM: TDMFirenet; const Apelido: String; Log: TStrings; T: TFDTransaction);
//RealizarBaixaEstoque do FormNfceFuncoes (saida 'NFCE-<codigo>'), com os eventos da TBEstoque do Firenet (saldo do produto e do
//almoxarifado, data, ultimo preco e preco medio de venda), como no MovimentarEstoque do NfeFinalizacao.
var
  Q: TFDQuery;
  Produto, ProdutoReal: Integer;
  Quantidade, EstoqueAnterior, ValorUnit: Extended;
begin
  if DM.TBNfceNFC_MOVIMENTAESTOQUE.Value<>'S' then
  begin
    Log.Add('SEM MOVIMENTAÇÃO DE ESTOQUE.');
    Exit;
  end;
  Q:=NovaQuery(DM,T);
  try
    DM.TBEstoque.Close;
    DM.TBEstoque.Open;
    AbrirItensNfce(DM);
    DM.TBNfceItens.First;
    while not DM.TBNfceItens.Eof do
    begin
      ProdutoReal:=DM.TBNfceItensNCI_PRODUTOREAL.Value;
      if ProdutoReal=0 then Produto:=DM.TBNfceItensNCI_PRODUTO.Value else Produto:=ProdutoReal;

      Q.Close;
      Q.SQL.Text:='select PRO_NOME, PRO_TIPO, PRO_ESTOQUEATUAL from PRODUTOS where PRO_CODIGO=:produto';
      Q.ParamByName('produto').AsInteger:=Produto;
      Q.Open;
      if Q.FieldByName('PRO_TIPO').AsString='P' then //so baixa produto; servico nao.
      begin
        Quantidade:=DM.TBNfceItensNCI_QUANTIDADE.AsExtended*DM.TBNfceItensNCI_CONVERSAO.AsExtended;
        EstoqueAnterior:=Q.FieldByName('PRO_ESTOQUEATUAL').AsExtended;
        if (ProdutoReal=0) or (Quantidade=0) then
        ValorUnit:=DM.TBNfceItensNCI_VALORUNIT.AsExtended else
        ValorUnit:=DM.TBNfceItensNCI_VALORTOTAL.AsExtended/Quantidade;

        DM.TBEstoque.Insert;
        DM.TBEstoqueEST_DATA.Value:=Date;
        DM.TBEstoqueEST_DTCADASTRO.Value:=Date;
        DM.TBEstoqueEST_HRCADASTRO.Value:=Time;
        DM.TBEstoqueEST_TIPODOCTO.Value:='OUTROS';
        DM.TBEstoqueEST_PRODUTOREAL.Value:=0;
        DM.TBEstoqueEST_ALMOXARIFADO.Value:=DM.TBNfceItensNCI_ALMOXARIFADO.Value;
        DM.TBEstoqueEST_CLIENTE.Value:=DM.TBNfceNFC_CLIENTE.Value;
        DM.TBEstoqueEST_CONVERSAO.Value:=DM.TBNfceItensNCI_CONVERSAO.Value;
        DM.TBEstoqueEST_DESCRICAO.Value:='BAIXA AUTOMATICA NOTA FISCAL CONSUMIDOR ELETRONICA';
        DM.TBEstoqueEST_NUMDOCTO.Value:='NFCE-'+IntToStr(DM.TBNfceNFC_CODIGO.Value);
        DM.TBEstoqueEST_PRODUTO.Value:=Produto;
        if ProdutoReal<>0 then
        DM.TBEstoqueEST_PRODUTOREAL.Value:=DM.TBNfceItensNCI_PRODUTO.Value; //codigo do produto que originou a baixa do outro.
        DM.TBEstoqueEST_QUANTIDADE.Value:=Quantidade;
        DM.TBEstoqueEST_QUANTIDADEREAL.Value:=DM.TBNfceItensNCI_QUANTIDADE.Value;
        DM.TBEstoqueEST_TRANSACAO.Value:='S';
        DM.TBEstoqueEST_VALORUNIT.Value:=ValorUnit;
        DM.TBEstoqueEST_VENDEDOR.Value:=DM.TBNfceNFC_VENDEDOR.Value;
        DM.TBEstoqueEST_DTATUALIZACAO.Value:=Date;
        DM.TBEstoqueEST_HRATUALIZACAO.Value:=Time;
        DM.TBEstoqueEST_USUARIO.Value:=Apelido;
        DM.TBEstoqueEST_ESTOQUEANTERIOR.Value:=EstoqueAnterior;
        DM.TBEstoqueEST_ESTOQUEPOSTERIOR.Value:=EstoqueAnterior-Quantidade;
        DM.TBEstoque.Post;

        Q.Close;
        Q.SQL.Text:='update PRODUTOS set PRO_ESTOQUEATUAL=(PRO_ESTOQUEATUAL - :quantidade), PRO_DTULTVENDA=:dtultvenda, '+
                    'PRO_PRECOVENDAULT=:valorunit, PRO_PRECOVENDAMEDIO=(:valorunit + PRO_PRECOVENDA)/2 where PRO_CODIGO=:produto';
        Q.ParamByName('dtultvenda').AsDate:=DM.TBNfceNFC_DTEMISSAO.Value;
        Q.ParamByName('valorunit').AsFMTBCD:=ValorUnit;
        Q.ParamByName('produto').AsInteger:=Produto;
        Q.ParamByName('quantidade').AsFloat:=Quantidade;
        Q.ExecSQL;

        Q.SQL.Text:='update PRODUTOSQTDE set PRQ_QUANTIDADE=(PRQ_QUANTIDADE - :quantidade) '+
                    'where PRQ_PRODUTO=:produto and PRQ_ALMOXARIFADO=:almoxarifado';
        Q.ParamByName('produto').AsInteger:=Produto;
        Q.ParamByName('quantidade').AsFloat:=Quantidade;
        Q.ParamByName('almoxarifado').AsInteger:=DM.TBNfceItensNCI_ALMOXARIFADO.Value;
        Q.ExecSQL;
        Log.Add(Alinhar(DM.TBNfceItensNCI_DESCRICAO.Value,50,False,'.')+': -> '+FloatToStr(EstoqueAnterior)+' - '+
                FloatToStr(Quantidade)+' = '+FloatToStr(EstoqueAnterior-Quantidade));
      end;
      DM.TBNfceItens.Next;
    end;
    DM.TBEstoque.Close;
  finally
    Q.Free;
  end;
end;

//###### FINANCEIRO #######

procedure GerarReceber(DM: TDMFirenet; const NumDocto, Status, TipoDocto: String; Conta, ParcelaNum, ParcelaQtde: Integer;
  Vencimento: TDate; Valor, ValorSemDesconto: Extended; const Apelido: String);
//GerarReceber do FuncoesFirenet do Firenet com os padroes do AfterInsert e do BeforePost da TBReceber (RealizarContasReceber do
//FormNfceFuncoes: representante = vendedor; status B = parcela paga na hora).
begin
  DM.TBReceber.Close;
  DM.TBReceber.ParamByName('codigo').AsInteger:=-1;
  DM.TBReceber.Open;
  DM.TBReceber.Insert;
  try
    DM.TBReceberREE_ACRESCIMOPORC.AsExtended:=0;
    DM.TBReceberREE_ACRESCIMOVALOR.AsExtended:=0;
    DM.TBReceberREE_DESCPORCVENCIMENTO.AsExtended:=0;
    DM.TBReceberREE_DTCADASTRO.AsDateTime:=Date;
    DM.TBReceberREE_HRCADASTRO.AsDateTime:=Time;
    DM.TBReceberREE_PORCJUROS.AsExtended:=DM.TBParametrosPAR_JUROSMENSAL.AsExtended;
    DM.TBReceberREE_VALORACESSORIAS.AsExtended:=0;
    DM.TBReceberREE_CLIENTE.Value:=DM.TBNfceNFC_CLIENTE.Value;
    DM.TBReceberREE_CONTA.Value:=Conta;
    DM.TBReceberREE_DESCRICAO.AsString:='LANCAMENTO AUTOMATICO NFCE-'+IntToStr(DM.TBNfceNFC_CODIGO.Value);
    DM.TBReceberREE_DTEMISSAO.AsDateTime:=Date;
    DM.TBReceberREE_DTJUROSAPOS.AsDateTime:=Vencimento+DM.TBParametrosPAR_REE_DTJUROSAPOS.AsInteger;
    DM.TBReceberREE_DTVENCIMENTO.AsDateTime:=Vencimento;
    DM.TBReceberREE_NUMDOCTO.AsString:=NumDocto;
    DM.TBReceberREE_PARCELANUM.Value:=ParcelaNum;
    DM.TBReceberREE_PARCELAQTDE.Value:=ParcelaQtde;
    DM.TBReceberREE_RECEITA.Value:=DM.TBParametrosPAR_RECEITAPADRAO.AsInteger;
    DM.TBReceberREE_REPRESENTANTE.Value:=DM.TBNfceNFC_VENDEDOR.Value;
    DM.TBReceberREE_STATUS.AsString:=Status;
    DM.TBReceberREE_TIPODOCTO.AsString:=TipoDocto;
    DM.TBReceberREE_VALOR.AsExtended:=Valor;
    DM.TBReceberREE_VALORSEMDESCONTO.AsExtended:=ValorSemDesconto;
    if (not DM.TBNfceNFC_VENDA.IsNull) and (DM.TBNfceNFC_VENDA.Value<>0) then
    DM.TBReceberREE_VENDA.Value:=DM.TBNfceNFC_VENDA.Value;
    DM.TBReceberREE_VENDEDOR.Value:=DM.TBNfceNFC_VENDEDOR.Value;
    if Status='B' then
    begin
      DM.TBReceberREE_TIPOBAIXA.AsString:='T';
      DM.TBReceberREE_VALORPAGO.AsExtended:=Valor;
      DM.TBReceberREE_DTPAGAMENTO.AsDateTime:=Vencimento;
      DM.TBReceberREE_BAIXADOPOR.AsString:=Apelido;
      DM.TBReceberREE_DIASATRASO.Value:=0;
    end else
    DM.TBReceberREE_VALORPAGO.AsExtended:=0;
    DM.TBReceberREE_DTATUALIZACAO.AsDateTime:=Date;
    DM.TBReceberREE_HRATUALIZACAO.AsDateTime:=Time;
    DM.TBReceberREE_USUARIO.AsString:=Apelido;
    if Vencimento<Date then
    DM.TBReceberREE_DIASPRAZO.Value:=0 else
    DM.TBReceberREE_DIASPRAZO.Value:=DaysBetween(Vencimento,Date);
    DM.TBReceber.Post;
  except
    if DM.TBReceber.State in [dsInsert, dsEdit] then DM.TBReceber.Cancel;
    raise;
  end;
  DM.TBReceber.Close;
end;

procedure GerarFinanceiro(DM: TDMFirenet; VendedorCaixa: Integer; const Apelido: String; Log: TStrings);
//RealizarContasReceber do FormNfceFuncoes: para cada forma de pagamento usada, as parcelas da condicao dela (mesma divisao do
//Firenet); a parcela que vence na emissao, com CPG_BAIXARPRIMEIRAPARC='S', ja nasce paga e vai para o fluxo de caixa.
var
  ValorPagamento, ValorParcela, ValorParcelaSemDesconto, SomaParcelas, SomaParcelasSemDesconto, ValorSemDesconto, Troco: Extended;
  ParcelaAtual, DiasPrimeiraParcela, Sequencia: Integer;
  Vencimento: TDate;
  Documento, NumDocto: String;
begin
  if DM.TBNfceNFC_MOVIMENTAFINANCEIRO.Value<>'S' then
  begin
    Log.Add('SEM MOVIMENTAÇÃO FINANCEIRA.');
    Exit;
  end;
  Documento:='NFCE-'+IntToStr(DM.TBNfceNFC_CODIGO.Value);
  Troco:=DM.TBNfceNFC_VALORTROCO.AsExtended;
  Sequencia:=0;

  AbrirPagamentosNfce(DM);
  DM.TBNfcePagamentos.First;
  while not DM.TBNfcePagamentos.Eof do
  begin
    ValorPagamento:=DM.TBNfcePagamentosNCP_VALOR.AsExtended;
    //o troco sai do dinheiro.
    if (Troco>0) and (Copy(DM.TBNfcePagamentosCPG_MEIOPAGAMENTO.Value,1,2)='01') then
    begin
      ValorPagamento:=ValorPagamento-Troco;
      Troco:=0;
    end;
    ValorPagamento:=Decimais(ValorPagamento,2);

    if ValorPagamento>0 then
    begin
      DM.TBCondicoes.Close;
      DM.TBCondicoes.ParamByName('codigo').AsInteger:=DM.TBNfcePagamentosNCP_CONDICAO.Value;
      DM.TBCondicoes.Open;
      DM.TBCondicoesItens.Close;
      DM.TBCondicoesItens.Open;
      if DM.TBCondicoesItens.IsEmpty or (DM.TBCondicoesCPG_TOTALPARCELAS.Value<=0) then
      raise Exception.Create('A condição de pagamento '+DM.TBCondicoesCPG_DESCRICAO.Value+' não tem parcelas configuradas.');
      if DM.TBCondicoesCPG_CONTA.Value=0 then
      raise Exception.Create('A condição de pagamento '+DM.TBCondicoesCPG_DESCRICAO.Value+' não tem conta configurada.');

      //o desconto do cupom e dividido pelas formas de pagamento, na proporcao do valor de cada uma.
      ValorSemDesconto:=ValorPagamento;
      if DM.TBNfceNFC_VALORTOTAL.AsExtended>0 then
      ValorSemDesconto:=ValorPagamento+DM.TBNfceNFC_DESCVALOR.AsExtended*(ValorPagamento/DM.TBNfceNFC_VALORTOTAL.AsExtended);

      ParcelaAtual:=0;
      DM.TBCondicoesItens.First;
      DiasPrimeiraParcela:=DM.TBCondicoesItensCPI_DIAS.Value;
      SomaParcelas:=0;
      SomaParcelasSemDesconto:=0;
      while not DM.TBCondicoesItens.Eof do
      begin
        Inc(ParcelaAtual);
        Inc(Sequencia);

        //vencimento.
        if DM.TBCondicoesCPG_MENSAL.Value='S' then
        begin
          if (ParcelaAtual=1) and (DM.TBCondicoesItensCPI_DIAS.Value=0) then
          Vencimento:=DM.TBNfceNFC_DTEMISSAO.Value else
          if DiasPrimeiraParcela=0 then
          Vencimento:=IncMonth(DM.TBNfceNFC_DTEMISSAO.Value,ParcelaAtual-1) else
          Vencimento:=IncMonth(DM.TBNfceNFC_DTEMISSAO.Value,ParcelaAtual);
        end else
        Vencimento:=DM.TBNfceNFC_DTEMISSAO.Value+DM.TBCondicoesItensCPI_DIAS.Value;

        //valor da parcela.
        if (DM.TBCondicoesCPG_PARCELASIGUAIS.Value='S') and (Frac(ValorPagamento / DM.TBCondicoesCPG_TOTALPARCELAS.Value)=0) then
        begin
          ValorParcela:=ValorPagamento / DM.TBCondicoesCPG_TOTALPARCELAS.Value;
          ValorParcelaSemDesconto:=ValorSemDesconto / DM.TBCondicoesCPG_TOTALPARCELAS.Value;
        end else
        begin
          ValorParcela:=(ValorPagamento/100.00)*DM.TBCondicoesItensCPI_PORCENTAGEM.AsExtended;
          ValorParcelaSemDesconto:=(ValorSemDesconto/100.00)*DM.TBCondicoesItensCPI_PORCENTAGEM.AsExtended;
        end;
        ValorParcela:=Decimais(ValorParcela,2);
        ValorParcelaSemDesconto:=Decimais(ValorParcelaSemDesconto,2);
        SomaParcelas:=SomaParcelas+ValorParcela;
        SomaParcelasSemDesconto:=SomaParcelasSemDesconto+ValorParcelaSemDesconto;

        //a ultima parcela fica com a diferenca dos arredondamentos.
        if ParcelaAtual=DM.TBCondicoesCPG_TOTALPARCELAS.Value then
        begin
          ValorParcela:=Decimais(ValorParcela+(ValorPagamento-SomaParcelas),2);
          ValorParcelaSemDesconto:=Decimais(ValorParcelaSemDesconto+(ValorSemDesconto-SomaParcelasSemDesconto),2);
        end;

        NumDocto:=Documento+'/'+Alinhar(IntToStr(Sequencia),2,True,'0');
        if (Vencimento=DM.TBNfceNFC_DTEMISSAO.Value) and (DM.TBCondicoesCPG_BAIXARPRIMEIRAPARC.Value='S') then
        begin
          GerarReceber(DM,NumDocto,'B',DM.TBCondicoesCPG_FORMAPAGTO.Value,DM.TBCondicoesCPG_CONTA.Value,ParcelaAtual,
                       DM.TBCondicoesCPG_TOTALPARCELAS.Value,Vencimento,ValorParcela,ValorParcelaSemDesconto,Apelido);
          if not LancarFluxoCaixa(DM,ValorParcela,DM.TBCondicoesCPG_CONTA.Value,VendedorCaixa,DM.TBNfceNFC_CLIENTE.Value,0,
                                  DM.TBNfceNFC_NOME.Value,'','E','LANCAMENTO AUTOMATICO '+Documento,
                                  'NOTA FISCAL CONSUMIDOR ELETRONICA',DM.TBCondicoesCPG_FORMAPAGTO.Value,Documento,Apelido) then
          raise Exception.Create('Não foi possível lançar a parcela '+NumDocto+' no fluxo de caixa (conta '+
                                 IntToStr(DM.TBCondicoesCPG_CONTA.Value)+').');
          Log.Add(NumDocto+'  '+DM.TBCondicoesCPG_DESCRICAO.Value+'  '+FormatDateTime('dd"/"mm"/"yyyy',Vencimento)+'  '+
                  Format('%m',[ValorParcela])+'  BAIXADO');
        end else
        begin
          GerarReceber(DM,NumDocto,'A',DM.TBCondicoesCPG_FORMAPAGTO.Value,DM.TBCondicoesCPG_CONTA.Value,ParcelaAtual,
                       DM.TBCondicoesCPG_TOTALPARCELAS.Value,Vencimento,ValorParcela,ValorParcelaSemDesconto,Apelido);
          Log.Add(NumDocto+'  '+DM.TBCondicoesCPG_DESCRICAO.Value+'  '+FormatDateTime('dd"/"mm"/"yyyy',Vencimento)+'  '+
                  Format('%m',[ValorParcela])+'  ABERTO');
        end;
        DM.TBCondicoesItens.Next;
      end;
    end;
    DM.TBNfcePagamentos.Next;
  end;
  DM.TBNfcePagamentos.Close;
end;

//###### PEDIDO DE VENDA (DAV) #######

procedure SincronizarPedido(DM: TDMFirenet; Log: TStrings; T: TFDTransaction);
//SincronizarPedidoDeVenda do FormNfceFuncoes: o pedido que virou NFC-e fica igual a ela. Os campos vao pelo nome (VED_x = NFC_x e
//VEI_x = NCI_x, os que existem nas duas tabelas); os itens do pedido sao apagados e gravados de novo.
const
  NaoCopiarCapa=',CODIGO,DTCADASTRO,HRCADASTRO,VENDA,NFE,NFCE,NOTA,CHAVEACESSO,CODIGONUMERICO,PROTOCOLO,PROTOCOLODH,MODELO,SERIE,'+
                'TIPOEMISSAO,FINALIDADE,DAV,';
var
  Q, QI: TFDQuery;
  Venda, Campo, i: Integer;
  F, Destino: TField;
  Sufixo: String;
begin
  if DM.TBNfceNFC_VENDA.IsNull or (DM.TBNfceNFC_VENDA.Value=0) then Exit;
  Venda:=DM.TBNfceNFC_VENDA.Value;
  Q:=NovaQuery(DM,T);
  QI:=NovaQuery(DM,T);
  try
    Q.UpdateOptions.UpdateTableName:='VENDAS';
    Q.UpdateOptions.KeyFields:='VED_CODIGO';
    Q.UpdateOptions.UpdateMode:=upWhereKeyOnly;
    Q.SQL.Text:='select * from VENDAS where VED_CODIGO=:codigo';
    Q.ParamByName('codigo').AsInteger:=Venda;
    Q.Open;
    if Q.IsEmpty then
    begin
      Log.Add('Pedido de venda '+Venda.ToString+' não encontrado: não foi sincronizado.');
      Exit;
    end;
    Q.Edit;
    for i:=0 to DM.TBNfce.FieldCount-1 do
    begin
      F:=DM.TBNfce.Fields[i];
      if not F.FieldName.StartsWith('NFC_') then Continue;
      Sufixo:=Copy(F.FieldName,5,MaxInt);
      if Pos(','+Sufixo+',',NaoCopiarCapa)>0 then Continue;
      Destino:=Q.FindField('VED_'+Sufixo);
      if Assigned(Destino) then Destino.Value:=F.Value;
    end;
    Destino:=Q.FindField('VED_CFOPDESC');
    if Assigned(Destino) then Destino.Value:=DM.TBNfceNAT_DESCRICAO.Value;
    Q.Post;
    Q.Close;

    Q.SQL.Text:='delete from VENDASITENS where VEI_VENDA=:codigo';
    Q.ParamByName('codigo').AsInteger:=Venda;
    Q.ExecSQL;

    Q.UpdateOptions.UpdateTableName:='VENDASITENS';
    Q.UpdateOptions.KeyFields:='VEI_CODIGO';
    Q.SQL.Text:='select * from VENDASITENS where VEI_CODIGO=-1';
    Q.Open;
    AbrirItensNfce(DM);
    DM.TBNfceItens.First;
    while not DM.TBNfceItens.Eof do
    begin
      Q.Append;
      QI.SQL.Text:='select gen_id(GEN_VENDASITENS,1) from RDB$DATABASE';
      QI.Open;
      Campo:=QI.Fields[0].AsInteger;
      QI.Close;
      for i:=0 to DM.TBNfceItens.FieldCount-1 do
      begin
        F:=DM.TBNfceItens.Fields[i];
        if not F.FieldName.StartsWith('NCI_') then Continue;
        Sufixo:=Copy(F.FieldName,5,MaxInt);
        if (Sufixo='CODIGO') or (Sufixo='NOTA') then Continue;
        Destino:=Q.FindField('VEI_'+Sufixo);
        if Assigned(Destino) then Destino.Value:=F.Value;
      end;
      Q.FieldByName('VEI_CODIGO').AsInteger:=Campo;
      Q.FieldByName('VEI_VENDA').AsInteger:=Venda;
      Q.Post;
      DM.TBNfceItens.Next;
    end;
    Log.Add('Pedido de venda '+Venda.ToString+' atualizado com a NFC-e.');
  finally
    QI.Free;
    Q.Free;
  end;
end;

//###### CONCLUSAO #######

procedure ConcluirNfce(DM: TDMFirenet; const Apelido: String; VendedorCaixa: Integer; Finalizar: Boolean; Log: TStrings);
var
  Transacao: TFDTransaction;
  Q: TFDQuery;
  Codigo: Integer;
begin
  DM.AbrirEmpresaParametros;
  Codigo:=DM.TBNfceNFC_CODIGO.Value;
  Transacao:=TFDTransaction.Create(nil);
  try
    Transacao.Connection:=DM.FDConnection1;
    Transacao.Options.Isolation:=xiReadCommitted;
    UsarTransacao(DM,Transacao);
    Transacao.StartTransaction;
    try
      MovimentarEstoque(DM,Apelido,Log,Transacao);
      GerarFinanceiro(DM,VendedorCaixa,Apelido,Log);
      SincronizarPedido(DM,Log,Transacao);

      Q:=NovaQuery(DM,Transacao);
      try
        //EliminarCondicoesPagamentoNaoUtilizadas do FormNfcePagamento.
        Q.SQL.Text:='delete from NFCEPAGAMENTOS where NCP_VALOR=0 and NCP_NFCE=:nfce';
        Q.ParamByName('nfce').AsInteger:=Codigo;
        Q.ExecSQL;
        if Finalizar then
        begin
          Q.SQL.Text:='update NFCE set NFC_STATUS=''F'' where NFC_CODIGO=:codigo and NFC_STATUS=''A''';
          Q.ParamByName('codigo').AsInteger:=Codigo;
          Q.ExecSQL;
          if Q.RowsAffected=0 then
          raise Exception.Create('A NFC-e '+Codigo.ToString+' não está mais em aberto.');
        end;
      finally
        Q.Free;
      end;
      Transacao.Commit;
    except
      if Transacao.Active then Transacao.Rollback;
      raise;
    end;
  finally
    UsarTransacao(DM,nil);
    Transacao.Free;
  end;
end;

end.
