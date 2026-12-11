//Atualizacoes:
//2026.12.03 - Criada: finalizacao da NFe pelo Angus (rota firenet/nfes, op finalizar), port do FinalizarNota1Click do FormNfe e do
//             FormNfeFinalizar do Firenet: sincroniza o pedido de venda, baixa/entrada no estoque, contas a receber (e fluxo de caixa
//             da primeira parcela baixada), status F e programa de pontos.
//2026.12.04 - REE_REPRESENTANTE gravado pela TBReceber (campo incluido no DM pelo usuario), no lugar do update depois do Post.
//2026.12.04 - Parametros lidos da TBParametros do DM (os campos ja existiam), no lugar da query propria.
//2026.12.04 - Tudo numa transacao so (pedido de venda, estoque, contas a receber, fluxo de caixa, status e pontos): se uma etapa
//             falhar, nada fica gravado. A falha no lancamento do fluxo de caixa agora interrompe (antes so ia para o log).
//2026.12.07 - MovimentarEstoque e CalcularPontos com Estorno (cancelamento da NF-e, FormNfeCancelar do Firenet: a movimentacao ao
//             contrario e a saida dos pontos); essas funcoes, o SincronizarPedidoDeVenda e os auxiliares passaram para a interface,
//             para o NfeCancelamento usar.
unit NfeFinalizacao;

//##############################################################################
// Ordem do Firenet: SincronizarPedidoDeVenda (o pedido fica igual a NFe) e o  //
// FormShow do FormNfeFinalizar. Trocas:                                       //
// - os eventos da TBEstoque (AfterInsert/BeforePost/AfterPost), da TBReceber //
//   e da TBPontos do Firenet foram trazidos para ca (o DM do Phill nao tem); //
// - GerarFluxoCaixa -> LancarFluxoCaixa (FuncoesFirenet do Phill, o mesmo da //
//   baixa de boletos); o vendedor do caixa e o do usuario (DM.UsuarioVendedor //
//   no Firenet) ou, sem ele, o da nota;                                       //
// - o envio automatico por e-mail (PAR_NFEEMAILAUTOMATICO) nao foi portado;  //
// - as conferencias (condicao, conta, produtos) sao feitas antes de gravar;  //
// - tudo numa transacao so (UsarTransacao): no Firenet cada tabela gravava   //
//   na sua, e um erro no meio deixava o processo pela metade.                //
//##############################################################################

interface

uses System.SysUtils, System.Classes, System.JSON, Horse, FireDAC.Comp.Client, DataModFirenet;

type
  TParametrosFinalizacao = record
    ReceitaPadrao: Integer;
    DiasJurosApos: Integer;
    JurosMensal: Extended;
    ValorBoleto: Extended;
    STPrimeiraParcela, FretePrimeiraParcela, CalcularPontuacao: Boolean;
    CotacaoPontos: Extended;
  end;

function Finalizar(DM: TDMFirenet; Req: THorseRequest): TJSONObject;

//usadas tambem pelo cancelamento e pela inutilizacao da NF-e (NfeCancelamento).
function NovaQuery(DM: TDMFirenet; T: TFDTransaction = nil): TFDQuery;
procedure UsarTransacao(DM: TDMFirenet; T: TFDTransaction);
function LerParametros(DM: TDMFirenet): TParametrosFinalizacao;
procedure SincronizarPedidoDeVenda(DM: TDMFirenet; Log: TStrings; T: TFDTransaction);
procedure MovimentarEstoque(DM: TDMFirenet; const Apelido: String; Log: TStrings; T: TFDTransaction; Estorno: Boolean = False);
procedure CalcularPontos(DM: TDMFirenet; const P: TParametrosFinalizacao; const Apelido: String; Log: TStrings; T: TFDTransaction;
  Estorno: Boolean = False);

implementation
uses System.DateUtils, System.StrUtils, Data.DB, FireDAC.Stan.Intf, FireDAC.Stan.Option, DataSet.Serialize,
     Main, Funcoes, FuncoesFirenet;

const
  PrefixLog='NFE.FINALIZACAO: ';
  //campos copiados da NFe para o pedido de venda (SincronizarPedidoDeVenda do Firenet: VED_X := NFE_X e VEI_X := NFI_X).
  CamposCapa=
    'ALIQICMSCREDSN,BAIRRO,BASECOFINS,BASECOFINSST,BASEIBSCBS,BASEICMS,BASEICMSST,BASEII,BASEIPI,BASEIS,BASEISS,'+
    'BASEPIS,BASEPISST,CBSCREDPRES,CBSCREDPRESSUS,CBSDEVOLUCAO,CBSDIFERIMENTO,CBSMONO,CBSMONORETENCAO,CBSMONORETIDO,'+
    'CBSVALOR,CEP,CFOP,CFOPDESC,CIDADE,CIDADECODIGO,CLIENTE,CNPJ,COMISSAO,COMISSAOPOR,COMPLEMENTO,CONDICAO,'+
    'CONDICAOMEMO,CONTATO,CPF,CUSTOTOTAL,DESCPORC,DESCPORCCLIENTE,DESCPORCCONDICAO,DESCVALOR,DESTACARIMPOSTOS,'+
    'DIAPREFERENCIAL,DTATUALIZACAO,DTEMISSAO,DTPRESTSERVICO,ENDERECO,ENTRADASAIDA,ESPECIE,ESTADO,ESTADOCODIGO,'+
    'EXLOCAL,EXPEDIDOPOR,EXUFSAIDA,FONE1,FORMAPAGTO,FRETE,GOVERNAMENTAL,GOVERNAMENTALALIQRED,GOVERNAMENTALOP,'+
    'IBSCREDPRES,IBSCREDPRESSUS,IBSMONO,IBSMONORETENCAO,IBSMONORETIDO,IBSMUNDEVOLUCAO,IBSMUNDIFERIMENTO,IBSMUNVALOR,'+
    'IBSUFDEVOLUCAO,IBSUFDIFERIMENTO,IBSUFVALOR,IBSVALOR,IDESTRANGEIRO,IE,INFOADICFISCO,INFOCOMPLEMENTAR,LACRES,'+
    'LUCROPORC,LUCROVALOR,MANUAL,MARCA,MOVIMENTAESTOQUE,MOVIMENTAFINANCEIRO,NOME,NOTACREDITO,NOTADEBITO,NUMERO,'+
    'OBSERVACOES,PAIS,PAISCODIGO,PEDIDOCLIENTE,PESOBRUTO,PESOLIQ,REBOQUEPLACA,REBOQUEPLACAUF,REBOQUERNTC,'+
    'REPRESENTANTE,RG,SUFRAMA,SEQUENCIAITEM,TABELAPRECO,TIPOATENDIMENTO,TIPOCONSUMIDOR,TIPOOPERACAO,TOTALADUANA,'+
    'TOTALBRUTO,TOTALCOFINS,TOTALCOFINSST,TOTALCOMISSAO,TOTALFCP,TOTALFCPST,TOTALICMS,TOTALICMSCREDSN,TOTALICMSST,'+
    'TOTALICMSUFDEST,TOTALICMSUFREMET,TOTALII,TOTALIOF,TOTALIPI,TOTALIS,TOTALISS,TOTALISSDEDUCAO,TOTALISSDESCCOND,'+
    'TOTALISSDESCINCOND,TOTALISSOUTROS,TOTALISSRETENCAO,TOTALITENS,TOTALPIS,TOTALPISST,TOTALPRODUTOS,TOTALSERVICOS,'+
    'TOTALTRIBUTOS,TOTALTRIBUTOSEST,TOTALTRIBUTOSFED,TOTALTRIBUTOSIMP,TOTALTRIBUTOSMUN,TRANSPCIDADE,TRANSPCNPJ,'+
    'TRANSPCPF,TRANSPEMAIL,TRANSPENDERECO,TRANSPESTADO,TRANSPFONE,TRANSPIE,TRANSPNOME,TRANSPORTADORA,USUARIO,'+
    'VALORDESPACES,VALORFRETE,VALORSEGURO,VALORTOTAL,VALORTOTALRTC,VEICULOPLACA,VEICULOPLACAUF,VEICULORNTC,VENDEDOR,'+
    'VOLUMES,VOLUMESNUM';
  CamposItens=
    'ALIQCBS,ALIQCBSCREDPRES,ALIQCBSDIF,ALIQCBSEFE,ALIQCBSRED,ALIQCOFINS,ALIQCOFINSST,ALIQFCP,ALIQFCPST,'+
    'ALIQIBSCREDPRES,ALIQIBSMUN,ALIQIBSMUNDIF,ALIQIBSMUNEFE,ALIQIBSMUNRED,ALIQIBSUF,ALIQIBSUFDIF,ALIQIBSUFEFE,'+
    'ALIQIBSUFRED,ALIQICMS,ALIQICMSADICST,ALIQICMSINTER,ALIQICMSINTERPART,ALIQICMSRED,ALIQICMSST,ALIQICMSSTRET,'+
    'ALIQII,ALIQIPI,ALIQIS,ALIQISESP,ALIQISS,ALIQPIS,ALIQPISST,ALMOXARIFADO,BASECOFINS,BASECOFINSST,BASEIBSCBS,'+
    'BASEICMS,BASEICMSRED,BASEICMSST,BASEICMSSTRET,BASEII,BASEIPI,BASEIS,BASEISS,BASEPIS,BASEPISST,BENEFICIO,'+
    'CBSCREDITOPRES,CEST,CFOP,CIDADEISS,CLASSFISCAL,CLASSTRIBIBSCBS,CLASSTRIBIS,CODIGOBARRAS,CODIGOFAB,COMISSAO,'+
    'COMPLEMENTO,COMPOEBASEICMS,COMPOEBASEICMSST,COMPOETOTAL,CONVERSAO,CSTCOFINS,CSTIBSCBS,CSTICMS,CSTIPI,CSTIS,'+
    'CSTPIS,DESCMAX,DESCPORC,DESCRICAO,DESCVALOR,DESONERACAO,DFEREF,DFEREFITEM,DICNPJ,DIDATA,DIDESEMBARACODATA,'+
    'DIDESEMBARACOLOCAL,DIDESEMBARACOUF,DIEXPORTADORCOD,DIINTERMEDIO,DINUMERO,DITERCEIROUF,DITRANSPORTE,'+
    'DIVALORAFRMM,ENQUADRAMENTOIPI,EXCECAO,EXCHAVEACESSO,EXDRAWBACK,EXQUANTIDADE,EXREGISTRO,FCI,IBSCREDITOPRES,'+
    'INCENTIVOISS,INDICADORISS,INFOADICIONAL,LOCALIZACAO,LOTE,LUCROPORC,LUCROVALOR,MODICMS,MODICMSST,ORIGEM,PAISISS,'+
    'PEDIDOCLIENTE,PEDIDOCLIENTEITEM,PESO,PESOTOTAL,PRECOCUSTO,PRECOCUSTOTOTAL,PROCESSOISS,PRODUTO,PRODUTOREAL,'+
    'QUANTIDADE,QUANTIDADETROCA,SEQUENCIA,SERVICOISS,SOMACOFINSST,SOMAPISST,TIPO,TIPOISS,UNIDADE,VALORACESSORIAS,'+
    'VALORADUANA,VALORCBS,VALORCBSCREDPRES,VALORCBSCREDPRESSUS,VALORCBSDEV,VALORCBSDIF,VALORCOFINS,VALORCOFINSST,'+
    'VALORCOMISSAO,VALORFCP,VALORFCPST,VALORFRETE,VALORIBS,VALORIBSCREDPRES,VALORIBSCREDPRESSUS,VALORIBSMUN,'+
    'VALORIBSMUNDEV,VALORIBSMUNDIF,VALORIBSUF,VALORIBSUFDEV,VALORIBSUFDIF,VALORICMS,VALORICMSCREDSN,'+
    'VALORICMSDESONERADO,VALORICMSST,VALORICMSSTRET,VALORICMSSUBSTITUTO,VALORICMSUFDEST,VALORICMSUFREMET,VALORII,'+
    'VALORIOF,VALORIPI,VALORIS,VALORISS,VALORISSDEDUCAO,VALORISSDESCCOND,VALORISSDESCINCOND,VALORISSOUTROS,'+
    'VALORISSRETENCAO,VALORPIS,VALORPISST,VALORSEGURO,VALORTOTAL,VALORTOTALBRUTO,VALORTRIBUTOS,VALORTRIBUTOSEST,'+
    'VALORTRIBUTOSFED,VALORTRIBUTOSIMP,VALORTRIBUTOSMUN,VALORUNIT';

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

function NovaQuery(DM: TDMFirenet; T: TFDTransaction = nil): TFDQuery;
begin
  Result:=TFDQuery.Create(nil);
  Result.Connection:=DM.FDConnection1;
  if Assigned(T) then
  begin
    Result.Transaction:=T;
    Result.UpdateTransaction:=T;
  end;
end;

procedure UsarTransacao(DM: TDMFirenet; T: TFDTransaction);
//poe as tabelas do DM gravadas na finalizacao (TBEstoque, TBReceber e, pelo LancarFluxoCaixa, TBCaixa, TBContas e Query1) na
//transacao T; com T=nil, volta para as transacoes do DM.
  procedure Trocar(Q: TFDQuery; Original: TFDTransaction);
  begin
    Q.Close;
    if Assigned(T) then
    begin
      Q.Transaction:=T;
      Q.UpdateTransaction:=T;
    end else
    begin
      Q.Transaction:=Original;
      Q.UpdateTransaction:=nil;
    end;
  end;
begin
  Trocar(DM.TBEstoque,DM.TREstoque);
  Trocar(DM.TBReceber,DM.TRReceber);
  Trocar(DM.TBCaixa,DM.TRCaixa);
  Trocar(DM.TBContas,DM.TRContas);
  Trocar(DM.Query1,DM.TRQuery1);
end;

function Alinhar(const Texto: String; Tamanho: Integer; Direita: Boolean = False; Preenche: Char = ' '): String;
//AlignText do Firenet (corta se passar do tamanho).
begin
  Result:=Copy(Texto,1,Tamanho);
  while Length(Result)<Tamanho do
    if Direita then Result:=Preenche+Result else Result:=Result+Preenche;
end;

function LerParametros(DM: TDMFirenet): TParametrosFinalizacao;
//TBParametros do DM (aberta pelo AbrirEmpresaParametros).
begin
  Result.ReceitaPadrao:=DM.TBParametrosPAR_RECEITAPADRAO.AsInteger;
  Result.DiasJurosApos:=DM.TBParametrosPAR_REE_DTJUROSAPOS.AsInteger;
  Result.JurosMensal:=DM.TBParametrosPAR_JUROSMENSAL.AsExtended;
  Result.ValorBoleto:=DM.TBParametrosPAR_VALORBOLETO.AsExtended;
  Result.STPrimeiraParcela:=DM.TBParametrosPAR_STPRIMEIRAPARCELA.AsString='S';
  Result.FretePrimeiraParcela:=DM.TBParametrosPAR_FRETEPRIMEIRAPARCELA.AsString='S';
  Result.CalcularPontuacao:=DM.TBParametrosPAR_CALCULARPONTUACAO.AsString='S';
  Result.CotacaoPontos:=DM.TBParametrosPAR_COTACAOPONTOS.AsExtended;
end;

//###### PEDIDO DE VENDA #######

procedure SincronizarPedidoDeVenda(DM: TDMFirenet; Log: TStrings; T: TFDTransaction);
//SincronizarPedidoDeVenda do FormNfe: o pedido de venda fica igual a NFe (capa e itens; os itens do pedido sao apagados e gravados de
//novo). Queries proprias, sem os eventos da TBVendas/TBVendasItens, para copiar os valores da nota sem recalcular.
var
  Q: TFDQuery;
  Campo, Venda: Integer;
  Lista: TArray<String>;
  S: String;
begin
  if DM.TBNfeNFE_VENDA.IsNull or (DM.TBNfeNFE_VENDA.Value=0) then Exit;
  Venda:=DM.TBNfeNFE_VENDA.Value;

  Q:=NovaQuery(DM,T);
  try
    //capa.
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
    Lista:=String(CamposCapa).Split([',']);
    Q.Edit;
    for S in Lista do
      Q.FieldByName('VED_'+S).Value:=DM.TBNfe.FieldByName('NFE_'+S).Value;
    Q.Post;
    Q.Close;

    //itens: apaga e grava os da NFe.
    Q.SQL.Text:='delete from VENDASITENS where VEI_VENDA=:codigo';
    Q.ParamByName('codigo').AsInteger:=Venda;
    Q.ExecSQL;

    Q.UpdateOptions.UpdateTableName:='VENDASITENS';
    Q.UpdateOptions.KeyFields:='VEI_CODIGO';
    Q.SQL.Text:='select * from VENDASITENS where VEI_CODIGO=-1';
    Q.Open;
    Lista:=String(CamposItens).Split([',']);
    DM.TBNfeItens.First;
    while not DM.TBNfeItens.Eof do
    begin
      Q.Append;
      with NovaQuery(DM,T) do
      try
        SQL.Text:='select gen_id(GEN_VENDASITENS,1) from RDB$DATABASE';
        Open;
        Campo:=Fields[0].AsInteger;
      finally
        Free;
      end;
      Q.FieldByName('VEI_CODIGO').AsInteger:=Campo;
      for S in Lista do
        Q.FieldByName('VEI_'+S).Value:=DM.TBNfeItens.FieldByName('NFI_'+S).Value;
      Q.FieldByName('VEI_VENDA').AsInteger:=Venda; //codigo do pedido esta na capa.
      Q.Post;
      DM.TBNfeItens.Next;
    end;
    Log.Add('Pedido de venda '+Venda.ToString+' atualizado com a NFe.');
  finally
    Q.Free;
  end;
end;

//###### ESTOQUE #######

procedure MovimentarEstoque(DM: TDMFirenet; const Apelido: String; Log: TStrings; T: TFDTransaction; Estorno: Boolean = False);
//baixas/entradas no estoque do FormNfeFinalizar, com os eventos da TBEstoque do Firenet (AfterInsert, BeforePost e AfterPost: saldo do
//produto e do almoxarifado; na saida, data, ultimo preco e preco medio de venda).
//Estorno (cancelamento, FormNfeCancelar do Firenet): a movimentacao ao contrario (a saida volta para o estoque).
var
  Q: TFDQuery;
  Produto, ProdutoReal: Integer;
  Quantidade, EstoqueAnterior, ValorUnit: Extended;
  Transacao: String;
begin
  if DM.TBNfeNFE_MOVIMENTAESTOQUE.Value<>'S' then
  begin
    Log.Add('SEM MOVIMENTAÇÃO DE ESTOQUE.');
    Exit;
  end;
  Log.Add('====================================================================================');
  if Estorno then
  Log.Add('ESTORNANDO ITENS NO ESTOQUE... ') else
  Log.Add('REALIZANDO AS BAIXAS/ENTRADAS NO ESTOQUE... ');
  Log.Add('====================================================================================');
  if DM.TBNfeNFE_ENTRADASAIDA.Value='S' then Transacao:='S' else Transacao:='E';
  if Estorno then
  begin
    if Transacao='S' then Transacao:='E' else Transacao:='S';
  end;

  Q:=NovaQuery(DM,T);
  try
    DM.TBEstoque.Close;
    DM.TBEstoque.Open;
    DM.TBNfeItens.First;
    while not DM.TBNfeItens.Eof do
    begin
      ProdutoReal:=DM.TBNfeItensNFI_PRODUTOREAL.Value;
      if ProdutoReal=0 then Produto:=DM.TBNfeItensNFI_PRODUTO.Value else Produto:=ProdutoReal;

      Q.Close;
      Q.SQL.Text:='select PRO_NOME, PRO_TIPO, PRO_ESTOQUEATUAL from PRODUTOS where PRO_CODIGO=:produto';
      Q.ParamByName('produto').AsInteger:=Produto;
      Q.Open;
      //so baixa se for produto, se for servico nao baixa.
      if Q.FieldByName('PRO_TIPO').AsString='P' then
      begin
        Quantidade:=DM.TBNfeItensNFI_QUANTIDADE.AsExtended*DM.TBNfeItensNFI_CONVERSAO.AsExtended;
        EstoqueAnterior:=Q.FieldByName('PRO_ESTOQUEATUAL').AsExtended;
        if Transacao='S' then
        Log.Add(Alinhar(Q.FieldByName('PRO_NOME').AsString,50,False,'.')+': -> '+FloatToStr(EstoqueAnterior)+' - '+FloatToStr(Quantidade)+' = '+FloatToStr(EstoqueAnterior-Quantidade)) else
        Log.Add(Alinhar(Q.FieldByName('PRO_NOME').AsString,50,False,'.')+': -> '+FloatToStr(EstoqueAnterior)+' + '+FloatToStr(Quantidade)+' = '+FloatToStr(EstoqueAnterior+Quantidade));

        if ProdutoReal=0 then
        ValorUnit:=DM.TBNfeItensNFI_VALORUNIT.AsExtended else
        ValorUnit:=DM.TBNfeItensNFI_VALORTOTAL.AsExtended/Quantidade;

        DM.TBEstoque.Insert;
        //AfterInsert da TBEstoque do Firenet.
        DM.TBEstoqueEST_DATA.Value:=Date;
        DM.TBEstoqueEST_DTCADASTRO.Value:=Date;
        DM.TBEstoqueEST_HRCADASTRO.Value:=Time;
        DM.TBEstoqueEST_TIPODOCTO.Value:='OUTROS';
        DM.TBEstoqueEST_PRODUTOREAL.Value:=0;
        //FormNfeFinalizar.
        DM.TBEstoqueEST_ALMOXARIFADO.Value:=DM.TBNfeItensNFI_ALMOXARIFADO.Value;
        DM.TBEstoqueEST_CLIENTE.Value:=DM.TBNfeNFE_CLIENTE.Value;
        DM.TBEstoqueEST_CONVERSAO.Value:=DM.TBNfeItensNFI_CONVERSAO.Value;
        if Estorno then
        DM.TBEstoqueEST_DESCRICAO.Value:='ESTORNO AUTOMATICO NOTA FISCAL ELETRONICA' else
        DM.TBEstoqueEST_DESCRICAO.Value:='BAIXA AUTOMATICA NOTA FISCAL ELETRONICA';
        DM.TBEstoqueEST_NUMDOCTO.Value:='NFE-'+IntToStr(DM.TBNfeNFE_CODIGO.Value);
        DM.TBEstoqueEST_PRODUTO.Value:=Produto;
        if ProdutoReal<>0 then
        DM.TBEstoqueEST_PRODUTOREAL.Value:=DM.TBNfeItensNFI_PRODUTO.Value; //codigo do produto que originou a baixa do outro.
        DM.TBEstoqueEST_QUANTIDADE.Value:=Quantidade;
        DM.TBEstoqueEST_QUANTIDADEREAL.Value:=DM.TBNfeItensNFI_QUANTIDADE.Value;
        DM.TBEstoqueEST_TRANSACAO.Value:=Transacao;
        DM.TBEstoqueEST_VALORUNIT.Value:=ValorUnit;
        DM.TBEstoqueEST_VENDEDOR.Value:=DM.TBNfeNFE_VENDEDOR.Value;
        //BeforePost da TBEstoque do Firenet.
        DM.TBEstoqueEST_DTATUALIZACAO.Value:=Date;
        DM.TBEstoqueEST_HRATUALIZACAO.Value:=Time;
        DM.TBEstoqueEST_USUARIO.Value:=Apelido;
        DM.TBEstoqueEST_ESTOQUEANTERIOR.Value:=EstoqueAnterior;
        if Transacao='E' then
        DM.TBEstoqueEST_ESTOQUEPOSTERIOR.Value:=EstoqueAnterior+Quantidade else
        DM.TBEstoqueEST_ESTOQUEPOSTERIOR.Value:=EstoqueAnterior-Quantidade;
        DM.TBEstoque.Post;

        //AfterPost da TBEstoque do Firenet: saldo do produto e do almoxarifado.
        Q.Close;
        if Transacao='E' then
        Q.SQL.Text:='update PRODUTOS set PRO_ESTOQUEATUAL=(PRO_ESTOQUEATUAL + :quantidade) where PRO_CODIGO=:produto' else
        begin
          Q.SQL.Text:='update PRODUTOS set PRO_ESTOQUEATUAL=(PRO_ESTOQUEATUAL - :quantidade), PRO_DTULTVENDA=:dtultvenda, '+
                      'PRO_PRECOVENDAULT=:valorunit, PRO_PRECOVENDAMEDIO=(:valorunit + PRO_PRECOVENDA)/2 where PRO_CODIGO=:produto';
          Q.ParamByName('dtultvenda').AsDate:=DM.TBNfeNFE_DTEMISSAO.Value;
          Q.ParamByName('valorunit').AsFMTBCD:=ValorUnit;
        end;
        Q.ParamByName('produto').AsInteger:=Produto;
        Q.ParamByName('quantidade').AsFloat:=Quantidade;
        Q.ExecSQL;

        Q.SQL.Text:='update PRODUTOSQTDE set PRQ_QUANTIDADE=(PRQ_QUANTIDADE '+IfThen(Transacao='E','+','-')+' :quantidade) '+
                    'where PRQ_PRODUTO=:produto and PRQ_ALMOXARIFADO=:almoxarifado';
        Q.ParamByName('produto').AsInteger:=Produto;
        Q.ParamByName('quantidade').AsFloat:=Quantidade;
        Q.ParamByName('almoxarifado').AsInteger:=DM.TBNfeItensNFI_ALMOXARIFADO.Value;
        Q.ExecSQL;
      end else
      Log.Add(Alinhar(Q.FieldByName('PRO_NOME').AsString,50,False,'.')+': -> serviço não é contabilizado.');

      DM.TBNfeItens.Next;
    end;
    DM.TBEstoque.Close;
    Log.Add('');
  finally
    Q.Free;
  end;
end;

//###### FINANCEIRO #######

procedure GerarReceber(DM: TDMFirenet; const P: TParametrosFinalizacao; const NumDocto, Status: String; Conta, ParcelaNum,
  ParcelaQtde: Integer; Vencimento: TDate; Valor, ValorSemDesconto: Extended; const Apelido: String);
//GerarReceber do FuncoesFirenet do Firenet, com os padroes do AfterInsert e do BeforePost da TBReceber. Status B = primeira parcela
//baixada na hora (pagamento no vencimento, que e a emissao).
begin
  DM.TBReceber.Close;
  DM.TBReceber.ParamByName('codigo').AsInteger:=-1;
  DM.TBReceber.Open;
  DM.TBReceber.Insert;
  try
    //AfterInsert da TBReceber do Firenet.
    DM.TBReceberREE_ACRESCIMOPORC.AsExtended:=0;
    DM.TBReceberREE_ACRESCIMOVALOR.AsExtended:=0;
    DM.TBReceberREE_DESCPORCVENCIMENTO.AsExtended:=0;
    DM.TBReceberREE_DTCADASTRO.AsDateTime:=Date;
    DM.TBReceberREE_HRCADASTRO.AsDateTime:=Time;
    DM.TBReceberREE_PORCJUROS.AsExtended:=P.JurosMensal;
    DM.TBReceberREE_VALORACESSORIAS.AsExtended:=0;
    //GerarReceber do Firenet.
    DM.TBReceberREE_CLIENTE.Value:=DM.TBNfeNFE_CLIENTE.Value;
    DM.TBReceberREE_CONTA.Value:=Conta;
    DM.TBReceberREE_DESCRICAO.AsString:='LANCAMENTO AUTOMATICO NFE-'+IntToStr(DM.TBNfeNFE_CODIGO.Value);
    DM.TBReceberREE_DTEMISSAO.AsDateTime:=Date;
    DM.TBReceberREE_DTJUROSAPOS.AsDateTime:=Vencimento+P.DiasJurosApos;
    DM.TBReceberREE_DTVENCIMENTO.AsDateTime:=Vencimento;
    DM.TBReceberREE_NUMDOCTO.AsString:=NumDocto;
    DM.TBReceberREE_PARCELANUM.Value:=ParcelaNum;
    DM.TBReceberREE_PARCELAQTDE.Value:=ParcelaQtde;
    DM.TBReceberREE_RECEITA.Value:=P.ReceitaPadrao;
    DM.TBReceberREE_REPRESENTANTE.Value:=DM.TBNfeNFE_REPRESENTANTE.Value;
    DM.TBReceberREE_STATUS.AsString:=Status;
    DM.TBReceberREE_TIPODOCTO.AsString:=DM.TBNfeNFE_FORMAPAGTO.Value;
    DM.TBReceberREE_VALOR.AsExtended:=Valor;
    DM.TBReceberREE_VALORSEMDESCONTO.AsExtended:=ValorSemDesconto;
    if (not DM.TBNfeNFE_VENDA.IsNull) and (DM.TBNfeNFE_VENDA.Value<>0) then
    DM.TBReceberREE_VENDA.Value:=DM.TBNfeNFE_VENDA.Value;
    DM.TBReceberREE_VENDEDOR.Value:=DM.TBNfeNFE_VENDEDOR.Value;
    if Status='B' then
    begin
      DM.TBReceberREE_TIPOBAIXA.AsString:='T';
      DM.TBReceberREE_VALORPAGO.AsExtended:=Valor;
      DM.TBReceberREE_DTPAGAMENTO.AsDateTime:=Vencimento;
      DM.TBReceberREE_BAIXADOPOR.AsString:=Apelido;
    end else
    DM.TBReceberREE_VALORPAGO.AsExtended:=0;
    //BeforePost da TBReceber do Firenet.
    DM.TBReceberREE_DTATUALIZACAO.AsDateTime:=Date;
    DM.TBReceberREE_HRATUALIZACAO.AsDateTime:=Time;
    DM.TBReceberREE_USUARIO.AsString:=Apelido;
    if Vencimento<Date then
    DM.TBReceberREE_DIASPRAZO.Value:=0 else
    DM.TBReceberREE_DIASPRAZO.Value:=DaysBetween(Vencimento,Date);
    if Status='B' then
    DM.TBReceberREE_DIASATRASO.Value:=0;
    DM.TBReceber.Post; //o codigo vem do GEN_RECEBER (RETURNING).
  except
    if DM.TBReceber.State in [dsInsert, dsEdit] then DM.TBReceber.Cancel;
    raise;
  end;
  DM.TBReceber.Close;
end;

procedure GerarFinanceiro(DM: TDMFirenet; const P: TParametrosFinalizacao; VendedorCaixa: Integer; const Apelido: String; Log: TStrings);
//contas a receber do FormNfeFinalizar (mesma divisao das parcelas do SimularCondicaoNfe) e o fluxo de caixa da primeira parcela baixada.
var
  ValorParcela, ValorParcelaSemDesconto, SomaParcelas, SomaParcelasSemDesconto, ValorTotal: Extended;
  ParcelaAtual, DiasPrimeiraParcela: Integer;
  Vencimento: TDate;
  A, M, D: Word;
  NumDocto, Documento, Linha: String;
begin
  if DM.TBNfeNFE_MOVIMENTAFINANCEIRO.Value<>'S' then
  begin
    Log.Add('SEM MOVIMENTAÇÃO FINANCEIRA.');
    Exit;
  end;
  Documento:='NFE-'+IntToStr(DM.TBNfeNFE_CODIGO.Value);
  Log.Add('====================================================================================');
  Log.Add('GERANDO LANCAMENTOS NO CONTAS A RECEBER E FLUXO DE CAIXA...');
  Log.Add('====================================================================================');
  Log.Add('Condição: '+IntToStr(DM.TBNfeNFE_CONDICAO.Value)+' - '+DM.TBNfeCPG_DESCRICAO.Value);
  Log.Add('------------------------------------------------------------------------------------');
  Log.Add('Num docto   Parcela Vencimento          Valor              %  Status');

  ParcelaAtual:=0;
  DM.TBCondicoesItens.First;
  DiasPrimeiraParcela:=DM.TBCondicoesItensCPI_DIAS.Value;

  ValorTotal:=DM.TBNfeNFE_VALORTOTAL.AsExtended;
  //Se soma ST na primeira parcela, pega o total e retira o valor do ST, senão fica com o total+ST.
  if P.STPrimeiraParcela then ValorTotal:=ValorTotal-DM.TBNfeNFE_TOTALICMSST.AsExtended;
  //Se soma FRETE, mesmo caso acima.
  if P.FretePrimeiraParcela then ValorTotal:=ValorTotal-DM.TBNfeNFE_VALORFRETE.AsExtended;

  SomaParcelas:=0;
  SomaParcelasSemDesconto:=0;
  while not DM.TBCondicoesItens.Eof do
  begin
    Inc(ParcelaAtual);
    //gera data de vencimento.
    if DM.TBCondicoesCPG_MENSAL.Value='S' then //condição com período mensal (30 dias).
    begin
      if (ParcelaAtual=1) and (DM.TBCondicoesItensCPI_DIAS.Value=0) then //primeira parcela com dias=0 é considerada entrada.
      Vencimento:=DM.TBNfeNFE_DTEMISSAO.Value else
      if DiasPrimeiraParcela=0 then
      Vencimento:=IncMonth(DM.TBNfeNFE_DTEMISSAO.Value,ParcelaAtual-1) else
      Vencimento:=IncMonth(DM.TBNfeNFE_DTEMISSAO.Value,ParcelaAtual);
    end else
    Vencimento:=DM.TBNfeNFE_DTEMISSAO.Value+DM.TBCondicoesItensCPI_DIAS.Value;
    if (DM.TBNfeNFE_DIAPREFERENCIAL.Value<>0) and (DM.TBCondicoesItensCPI_DIAS.Value>0) then
    begin
      DecodeDate(Vencimento,A,M,D);
      Vencimento:=EncodeDate(A,M,DM.TBNfeNFE_DIAPREFERENCIAL.Value);
    end;

    //checa se pode gerar o vencimento nos finais de semana ou somente dias úteis.
    if DM.TBCondicoesCPG_SOMENTEDIASUTEIS.Value='S' then
    begin
      if DayOfWeek(Vencimento)=1 then Vencimento:=Vencimento+1 else //domingo.
      if DayOfWeek(Vencimento)=7 then Vencimento:=Vencimento+2;     //sabado.
    end;

    //parcelas iguais se a divisao for exata; senao, a porcentagem do item da condicao.
    if (DM.TBCondicoesCPG_PARCELASIGUAIS.Value='S') and (Frac(ValorTotal / DM.TBCondicoesCPG_TOTALPARCELAS.Value)=0) then
    begin
      ValorParcela:=ValorTotal / DM.TBCondicoesCPG_TOTALPARCELAS.Value;
      ValorParcelaSemDesconto:=(ValorTotal+DM.TBNfeNFE_DESCVALOR.AsExtended)/DM.TBCondicoesCPG_TOTALPARCELAS.Value;
    end else
    begin
      ValorParcela:=(ValorTotal/100.00)*DM.TBCondicoesItensCPI_PORCENTAGEM.AsExtended;
      ValorParcelaSemDesconto:=((ValorTotal+DM.TBNfeNFE_DESCVALOR.AsExtended)/100.00)*DM.TBCondicoesItensCPI_PORCENTAGEM.AsExtended;
    end;

    //adiciona valor do boleto.
    if DM.TBNfeNFE_FORMAPAGTO.Value='BOLETO' then
    begin
      ValorParcela:=ValorParcela+P.ValorBoleto;
      ValorParcelaSemDesconto:=ValorParcelaSemDesconto+P.ValorBoleto;
    end;

    //ST ou Frete na primeira parcela?
    if ParcelaAtual=1 then
    begin
      if P.STPrimeiraParcela then
      begin
        ValorParcela:=ValorParcela+DM.TBNfeNFE_TOTALICMSST.AsExtended;
        ValorParcelaSemDesconto:=ValorParcelaSemDesconto+DM.TBNfeNFE_TOTALICMSST.AsExtended;
      end;
      if P.FretePrimeiraParcela then
      begin
        ValorParcela:=ValorParcela+DM.TBNfeNFE_VALORFRETE.AsExtended;
        ValorParcelaSemDesconto:=ValorParcelaSemDesconto+DM.TBNfeNFE_VALORFRETE.AsExtended;
      end;
    end;

    ValorParcela:=Decimais(ValorParcela,2);
    ValorParcelaSemDesconto:=Decimais(ValorParcelaSemDesconto,2);
    SomaParcelas:=SomaParcelas+ValorParcela;
    SomaParcelasSemDesconto:=SomaParcelasSemDesconto+ValorParcela;

    //verifica o valor da ultima parcela.
    if ParcelaAtual=DM.TBCondicoesCPG_TOTALPARCELAS.Value then
    begin
      if SomaParcelas > DM.TBNfeNFE_VALORTOTAL.AsExtended then ValorParcela:=ValorParcela-(SomaParcelas-DM.TBNfeNFE_VALORTOTAL.AsExtended) else
      if SomaParcelas < DM.TBNfeNFE_VALORTOTAL.AsExtended then ValorParcela:=ValorParcela+(DM.TBNfeNFE_VALORTOTAL.AsExtended-SomaParcelas);
      if SomaParcelasSemDesconto > DM.TBNfeNFE_VALORTOTAL.AsExtended+DM.TBNfeNFE_DESCVALOR.AsExtended then ValorParcelaSemDesconto:=ValorParcelaSemDesconto-(SomaParcelasSemDesconto-(DM.TBNfeNFE_VALORTOTAL.AsExtended+DM.TBNfeNFE_DESCVALOR.AsExtended)) else
      if SomaParcelasSemDesconto < DM.TBNfeNFE_VALORTOTAL.AsExtended+DM.TBNfeNFE_DESCVALOR.AsExtended then ValorParcelaSemDesconto:=ValorParcelaSemDesconto+((DM.TBNfeNFE_VALORTOTAL.AsExtended+DM.TBNfeNFE_DESCVALOR.AsExtended)-SomaParcelasSemDesconto);
    end;

    NumDocto:=Documento+'/'+Alinhar(IntToStr(ParcelaAtual),2,True,'0');
    Linha:=Alinhar(Documento,10)+'  '+Alinhar(IntToStr(ParcelaAtual),8)+FormatDateTime('dd"/"mm"/"yyyy',Vencimento)+
           Alinhar(Format('%m',[ValorParcela]),15,True)+Alinhar(Format('%8.2f',[DM.TBCondicoesItensCPI_PORCENTAGEM.AsExtended]),15,True);

    //gera os lancamentos no contas a receber.
    if (Vencimento=DM.TBNfeNFE_DTEMISSAO.Value) and (DM.TBCondicoesCPG_BAIXARPRIMEIRAPARC.Value='S') then
    begin
      GerarReceber(DM,P,NumDocto,'B',DM.TBCondicoesCPG_CONTA.Value,ParcelaAtual,DM.TBCondicoesCPG_TOTALPARCELAS.Value,
                   Vencimento,ValorParcela,ValorParcelaSemDesconto,Apelido);
      if not LancarFluxoCaixa(DM,ValorParcela,DM.TBCondicoesCPG_CONTA.Value,VendedorCaixa,DM.TBNfeNFE_CLIENTE.Value,0,
                              DM.TBNfeNFE_NOME.Value,'','E','LANCAMENTO AUTOMATICO '+Documento,'NOTA FISCAL ELETRONICA',
                              DM.TBNfeNFE_FORMAPAGTO.Value,Documento,Apelido) then
      raise Exception.Create('Não foi possível lançar a parcela '+IntToStr(ParcelaAtual)+' no fluxo de caixa (conta '+
                             IntToStr(DM.TBCondicoesCPG_CONTA.Value)+').');
      Log.Add(Linha+'  BAIXADO');
    end else
    begin
      GerarReceber(DM,P,NumDocto,'A',DM.TBCondicoesCPG_CONTA.Value,ParcelaAtual,DM.TBCondicoesCPG_TOTALPARCELAS.Value,
                   Vencimento,ValorParcela,ValorParcelaSemDesconto,Apelido);
      Log.Add(Linha+'  ABERTO');
    end;

    DM.TBCondicoesItens.Next;
  end;
end;

//###### PONTOS #######

procedure CalcularPontos(DM: TDMFirenet; const P: TParametrosFinalizacao; const Apelido: String; Log: TStrings; T: TFDTransaction;
  Estorno: Boolean = False);
//programa de pontos (TBPontos do DataMod2 do Firenet: AfterInsert, BeforePost e AfterPost, que atualiza o CLI_PONTOS).
//Estorno (cancelamento, FormNfeCancelar do Firenet): saida (S) dos pontos da nota.
var
  Q: TFDQuery;
  SaldoAnterior, Pontos, SaldoPosterior: Extended;
begin
  if not (P.CalcularPontuacao and (DM.TBNfeNFE_MOVIMENTAFINANCEIRO.Value='S') and (DM.TBNfeNFE_ENTRADASAIDA.Value='S')) then Exit;
  Log.Add('');
  Log.Add('====================================================================================');
  if Estorno then
  Log.Add('CANCELANDO PONTOS NO PROGRAMA DE PONTOS...') else
  Log.Add('CALCULANDO PONTOS NO PROGRAMA DE PONTOS...');
  Log.Add('====================================================================================');
  if P.CotacaoPontos=0 then
  begin
    Log.Add('Cotação dos pontos (PAR_COTACAOPONTOS) não informada nos parâmetros: pontos não calculados.');
    Exit;
  end;
  Q:=NovaQuery(DM,T);
  try
    Q.SQL.Text:='select CLI_PONTOS from CLIENTES where CLI_CODIGO=:cliente';
    Q.ParamByName('cliente').AsInteger:=DM.TBNfeNFE_CLIENTE.Value;
    Q.Open;
    if Q.IsEmpty then
    begin
      Log.Add('Codigo '+IntToStr(DM.TBNfeNFE_CLIENTE.Value)+' não encontrado no cadastro de clientes.');
      Exit;
    end;
    SaldoAnterior:=Q.FieldByName('CLI_PONTOS').AsExtended;
    Pontos:=DM.TBNfeNFE_VALORTOTAL.AsExtended/P.CotacaoPontos;
    if Estorno then
    SaldoPosterior:=SaldoAnterior-Pontos else
    SaldoPosterior:=SaldoAnterior+Pontos;
    Q.Close;

    Q.SQL.Text:='insert into PONTOS (PTS_CLIENTE, PTS_CODIGO, PTS_COTACAO, PTS_DESCRICAO, PTS_DTATUALIZACAO, PTS_DTCADASTRO, '+
                'PTS_ENTRADASAIDA, PTS_HRATUALIZACAO, PTS_HRCADASTRO, PTS_NUMDOCTO, PTS_PONTOS, PTS_SALDOANTERIOR, PTS_SALDOPOSTERIOR, '+
                'PTS_USUARIO, PTS_VALOR) values (:cliente, gen_id(GEN_PONTOS,1), :cotacao, :descricao, :data, :data, :entradasaida, :hora, '+
                ':hora, :numdocto, :pontos, :anterior, :posterior, :usuario, :valor)';
    Q.ParamByName('cliente').AsInteger:=DM.TBNfeNFE_CLIENTE.Value;
    Q.ParamByName('cotacao').AsFMTBCD:=P.CotacaoPontos;
    if Estorno then
    begin
      Q.ParamByName('descricao').AsString:='ESTORNO AUTOMATICO NFE '+IntToStr(DM.TBNfeNFE_CODIGO.Value);
      Q.ParamByName('entradasaida').AsString:='S';
    end else
    begin
      Q.ParamByName('descricao').AsString:='LANCAMENTO AUTOMATICO NFE '+IntToStr(DM.TBNfeNFE_CODIGO.Value);
      Q.ParamByName('entradasaida').AsString:='E';
    end;
    Q.ParamByName('data').AsDate:=Date;
    Q.ParamByName('hora').AsTime:=Time;
    Q.ParamByName('numdocto').AsString:='NFE-'+IntToStr(DM.TBNfeNFE_CODIGO.Value);
    Q.ParamByName('pontos').AsFMTBCD:=Pontos;
    Q.ParamByName('anterior').AsFMTBCD:=SaldoAnterior;
    Q.ParamByName('posterior').AsFMTBCD:=SaldoPosterior;
    Q.ParamByName('usuario').AsString:=Copy(Apelido,1,20);
    Q.ParamByName('valor').AsFMTBCD:=DM.TBNfeNFE_VALORTOTAL.AsExtended;
    Q.ExecSQL;

    Q.SQL.Text:='update CLIENTES set CLI_PONTOS=:pontos where CLI_CODIGO=:cliente';
    Q.ParamByName('pontos').AsFMTBCD:=SaldoPosterior;
    Q.ParamByName('cliente').AsInteger:=DM.TBNfeNFE_CLIENTE.Value;
    Q.ExecSQL;

    Log.Add('Saldo anterior: '+FloatToStr(SaldoAnterior));
    if Estorno then
    Log.Add('Pontos cancelados nesta compra: '+FloatToStr(Pontos)) else
    Log.Add('Pontos obtidos nesta compra: '+FloatToStr(Pontos));
    Log.Add('Saldo posterior: '+FloatToStr(SaldoPosterior));
  finally
    Q.Free;
  end;
end;

//###### OPERACAO #######

function Finalizar(DM: TDMFirenet; Req: THorseRequest): TJSONObject;
//op finalizar: NFE_CODIGO. Devolve {LOG (o texto do FormNfeFinalizar), NFE (a nota com os itens)}.
var
  NFE_CODIGO, VendedorCaixa: Integer;
  Apelido: String;
  P: TParametrosFinalizacao;
  Log: TStringList;
  Q: TFDQuery;
  Transacao: TFDTransaction;
  Retorno, Registro: TJSONObject;
begin
  Log:=TStringList.Create;
  try
    try
      NFE_CODIGO:=SoNumeros(Req.ContentFields.Field('NFE_CODIGO').AsString);
      Apelido:=ApelidoUsuario(Req);
      FormMain.Logar(PrefixLog+'(finalizar) '+NFE_CODIGO.ToString+' por '+Apelido);

      DM.TBNfe.Close;
      DM.TBNfe.ParamByName('codigo').AsInteger:=NFE_CODIGO;
      DM.TBNfe.Open;
      DM.TBNfeItens.Open;

      //checagens do FinalizarNota1Click.
      if DM.TBNfe.IsEmpty then raise Exception.Create('Nenhuma NFe selecionada.');
      if DM.TBNfeItens.IsEmpty then raise Exception.Create('Esta NFe ainda não tem itens.');
      if DM.TBNfeNFE_STATUS.Value='C' then raise Exception.Create('Esta NFe foi cancelada.');
      if DM.TBNfeNFE_STATUS.Value='F' then raise Exception.Create('NFe já finalizada.');
      if DM.TBNfeNFE_STATUS.Value='I' then raise Exception.Create('Esta NFe foi inutilizada.');
      if Trim(DM.TBNfeNFE_PROTOCOLO.Value)='' then raise Exception.Create('Esta NFe ainda não foi autorizada para uso.');

      DM.AbrirEmpresaParametros;
      P:=LerParametros(DM);

      //conferencias antes de gravar (o Firenet so descobria no meio do processo).
      if DM.TBNfeNFE_MOVIMENTAFINANCEIRO.Value='S' then
      begin
        DM.TBCondicoes.Close;
        DM.TBCondicoes.ParamByName('codigo').AsInteger:=DM.TBNfeNFE_CONDICAO.Value;
        DM.TBCondicoes.Open;
        DM.TBCondicoesItens.Open;
        if DM.TBCondicoes.IsEmpty then raise Exception.Create('Condição de pagamento '+DM.TBNfeNFE_CONDICAO.AsString+' não encontrada.');
        if DM.TBCondicoesItens.IsEmpty then raise Exception.Create('A condição de pagamento '+DM.TBNfeNFE_CONDICAO.AsString+' não tem parcelas.');
        if DM.TBCondicoesCPG_TOTALPARCELAS.Value=0 then raise Exception.Create('A condição de pagamento '+DM.TBNfeNFE_CONDICAO.AsString+' está sem o total de parcelas.');
        if DM.TBCondicoesCPG_CONTA.Value=0 then raise Exception.Create('A condição de pagamento '+DM.TBNfeNFE_CONDICAO.AsString+' está sem a conta.');
        if P.ReceitaPadrao=0 then raise Exception.Create('Informe a receita padrão nos parâmetros (PAR_RECEITAPADRAO).');
      end;
      if DM.TBNfeNFE_MOVIMENTAESTOQUE.Value='S' then
      begin
        Q:=NovaQuery(DM);
        try
          Q.SQL.Text:='select I.NFI_PRODUTO from NFEITENS I left join PRODUTOS P on P.PRO_CODIGO=iif(coalesce(I.NFI_PRODUTOREAL,0)=0,I.NFI_PRODUTO,I.NFI_PRODUTOREAL) '+
                      'where I.NFI_NOTA=:nfe and P.PRO_CODIGO is null';
          Q.ParamByName('nfe').AsInteger:=NFE_CODIGO;
          Q.Open;
          if not Q.IsEmpty then
          raise Exception.Create('O produto '+Q.Fields[0].AsString+' de um item da NFe não foi encontrado no cadastro.');
        finally
          Q.Free;
        end;
      end;

      //vendedor do fluxo de caixa: o do usuario (DM.UsuarioVendedor no Firenet) ou o da nota.
      VendedorCaixa:=VendedorUsuario(DM,Req);
      if VendedorCaixa=0 then VendedorCaixa:=DM.TBNfeNFE_VENDEDOR.Value;

      //tudo numa transacao so: se uma etapa falhar, nada fica gravado.
      Transacao:=TFDTransaction.Create(nil);
      try
        Transacao.Connection:=DM.FDConnection1;
        Transacao.Options.Isolation:=xiReadCommitted;
        UsarTransacao(DM,Transacao);
        Transacao.StartTransaction;
        try
          SincronizarPedidoDeVenda(DM,Log,Transacao);
          MovimentarEstoque(DM,Apelido,Log,Transacao);
          GerarFinanceiro(DM,P,VendedorCaixa,Apelido,Log);

          //finaliza a nota (so grava se ainda estiver em aberto: evita finalizar duas vezes em requisicoes simultaneas).
          Q:=NovaQuery(DM,Transacao);
          try
            Q.SQL.Text:='update NFE set NFE_STATUS=:status, NFE_BAIXADATA=:baixadata, NFE_BAIXAPOR=:baixapor where NFE_CODIGO=:codigo and NFE_STATUS=''A''';
            Q.ParamByName('status').AsString:='F';
            Q.ParamByName('baixadata').AsDate:=Date;
            Q.ParamByName('baixapor').AsString:=Copy(Apelido,1,20);
            Q.ParamByName('codigo').AsInteger:=NFE_CODIGO;
            Q.ExecSQL;
            if Q.RowsAffected=0 then
            raise Exception.Create('A NFe não está mais em aberto (foi alterada por outro usuário).');
          finally
            Q.Free;
          end;

          CalcularPontos(DM,P,Apelido,Log,Transacao);

          Transacao.Commit;
        except
          if Transacao.Active then Transacao.Rollback;
          raise;
        end;
      finally
        UsarTransacao(DM,nil);
        Transacao.Free;
      end;

      Log.Add('====================================================================================');
      Log.Add('FIM DO PROCESSO...');
      FormMain.Logar(PrefixLog+'(finalizar) '+NFE_CODIGO.ToString+' finalizada.');

      DM.TBNfe.Close;
      DM.TBNfe.Open;
      DM.TBNfeItens.Open;
      Registro:=DM.TBNfe.ToJSONObject;
      Registro.AddPair('ITENS',DM.TBNfeItens.ToJSONArray);

      Retorno:=TJSONObject.Create;
      Retorno.AddPair('LOG',Log.Text);
      Retorno.AddPair('NFE',Registro);
      Result:=TJSONObject.Create;
      Result.AddPair('erro','N');
      Result.AddPair('msg',Retorno);

    except on ex:Exception do
      begin
        FormMain.Logar(PrefixLog+'(finalizar) exception: '+ex.Message);
        if Log.Count>0 then
        Result:=RetornoErro(ex.Message+#13#10#13#10+'Nada foi gravado (a finalização foi desfeita). Etapas até o erro:'+#13#10+Log.Text) else
        Result:=RetornoErro(ex.Message);
      end;
    end;
  finally
    Log.Free;
  end;
end;

end.
