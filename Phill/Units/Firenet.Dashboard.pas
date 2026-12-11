//Atualizacoes:
//2026.12.10 - Criada: dashboard (FormDashboard do Firenet). Op geral (graficos da empresa) e op vendedor (numeros do vendedor no periodo).
//2026.12.10 - Op inicio (livre): cartoes do dia e avisos da pagina inicial do Angus.
unit Firenet.Dashboard;

//##############################################################################
// Port do FormDashboard do Firenet.                                          //
// geral: VENDAS (ultimos 12 meses), RECEBER (contas a receber em aberto nos  //
//   proximos 12 meses), MENSAIS (recebido x pago nos ultimos 12 meses) e     //
//   TOTAIS (a receber/pagar em dia e atrasado). Cada mes e {MES: 'mm/aaaa',  //
//   valores}; os meses sem movimento vem com zero.                           //
// vendedor: DATAINICIAL/DATAFINAL (aaaa-mm-dd) e VENDEDOR (0 = todos).       //
//   O usuario vendedor (USUEMP.USE_VENDEDOR) ve sempre o proprio vendedor.   //
//   Devolve os numeros do PngBitBtn1Click: clientes, vendas, classificacao   //
//   dos clientes, meta (ultima meta ativa do vendedor) e atendimentos por    //
//   via de contato.                                                          //
// Diferencas de proposito: os meses sao filtrados por faixa de datas (o      //
// Firenet cortava o primeiro mes no dia de hoje), a classificacao "ativos"   //
// conta a partir de 0 dias (quem comprou na data final ficava de fora), a    //
// meta e a do vendedor escolhido (o Firenet usava sempre o do usuario) e a   //
// meta diaria no ultimo dia nao divide por zero.                             //
// inicio (livre): CARTOES [{CHAVE, TITULO, VALOR, FORMATO, DETALHE, LINK}] e //
//   AVISOS [{NIVEL, TEXTO, LINK}] da pagina inicial; o que cada usuario ve  //
//   depende da op geral e do vendedor do usuario (veja a funcao Inicio).    //
//##############################################################################

interface

uses Horse, System.JSON, System.SysUtils, DataSet.Serialize, Main, DataModFirenet;

procedure RegistrarRotas;
procedure VerificarOperacao(Req: THorseRequest; Res: THorseResponse; Next: TProc);

function Geral(DM: TDMFirenet; Req: THorseRequest): TJSONObject;
function Vendedor(DM: TDMFirenet; Req: THorseRequest): TJSONObject;
function Inicio(DM: TDMFirenet; Req: THorseRequest): TJSONObject;

const
  PrefixLog='FIRENET.DASHBOARD: ';

implementation
uses System.DateUtils, System.Math, Acessos, Funcoes, FuncoesFirenet;

type
  TValoresMes = array of Double;

procedure RegistrarRotas;
begin
  THorse.AddCallback(FormMain.Privado()).Post('/firenet/dashboard', VerificarOperacao);
  //controle de acessos (Acessos.pas).
  RegistrarFuncao('firenet/dashboard','geral',   'Dashboard','Geral (empresa)');
  RegistrarFuncao('firenet/dashboard','vendedor','Dashboard','Vendedor');
  FormMain.Logar(PrefixLog+'Registrou rotas.');
end;

procedure VerificarOperacao(Req: THorseRequest; Res: THorseResponse; Next: TProc);
var
  DM: TDMFirenet;
  Retorno: TJSONObject;
  Operacao, Empresa: String;
begin
  DM:=nil;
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

      if Operacao='geral'    then Res.Send( Geral(DM,Req)    ).Status(200) else
      if Operacao='vendedor' then Res.Send( Vendedor(DM,Req) ).Status(200) else
      if Operacao='inicio'   then Res.Send( Inicio(DM,Req)   ).Status(200) else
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
  end;
end;

function Campo(Req: THorseRequest; const Nome: String): String;
begin
  Result:=Trim(Req.ContentFields.Field(Nome).AsString);
end;

function ValoresMensais(DM: TDMFirenet; Inicio: TDate; Meses: Integer; const SQL: String): TValoresMes;
//SQL com :datainicial/:datafinal que devolve ANO, MES e VALOR (agrupado); os meses sem linha ficam com zero.
var Indice: Integer;
begin
  SetLength(Result,Meses);
  for Indice:=0 to Meses-1 do Result[Indice]:=0;
  DM.Query1.Close;
  DM.Query1.SQL.Clear;
  DM.Query1.SQL.Add(SQL);
  DM.Query1.ParamByName('datainicial').AsDate:=Inicio;
  DM.Query1.ParamByName('datafinal').AsDate:=IncDay(IncMonth(Inicio,Meses),-1);
  DM.Query1.Open;
  while not DM.Query1.Eof do
  begin
    Indice:=(DM.Query1.FieldByName('ANO').AsInteger-YearOf(Inicio))*12+DM.Query1.FieldByName('MES').AsInteger-MonthOf(Inicio);
    if (Indice>=0) and (Indice<Meses) then
    Result[Indice]:=DM.Query1.FieldByName('VALOR').AsFloat;
    DM.Query1.Next;
  end;
  DM.Query1.Close;
end;

function MesesJSON(Inicio: TDate; const Campos: array of String; const Valores: array of TValoresMes): TJSONArray;
//[{MES: 'mm/aaaa', Campo1: valor, ...}] na ordem dos meses.
var Mes, Indice: Integer;
  Item: TJSONObject;
begin
  Result:=TJSONArray.Create;
  for Mes:=0 to Length(Valores[0])-1 do
  begin
    Item:=TJSONObject.Create;
    Item.AddPair('MES',FormatDateTime('mm/yyyy',IncMonth(Inicio,Mes)));
    for Indice:=0 to High(Campos) do
    Item.AddPair(Campos[Indice],TJSONNumber.Create(Valores[Indice][Mes]));
    Result.Add(Item);
  end;
end;

function Total(const Descricao: String; Valor: Double): TJSONObject;
begin
  Result:=TJSONObject.Create;
  Result.AddPair('DESCRICAO',Descricao);
  Result.AddPair('VALOR',TJSONNumber.Create(Valor));
end;

function Geral(DM: TDMFirenet; Req: THorseRequest): TJSONObject;
//FormCreate do FormDashboard: os quatro graficos da aba Dashboard Geral.
var
  Dados: TJSONObject;
  Totais: TJSONArray;
  InicioPassado, InicioFuturo: TDate;
  Vendas, Receber, Recebido, Pago: TValoresMes;
begin
  try
    FormMain.Logar(PrefixLog+'(geral)');
    InicioFuturo:=StartOfTheMonth(Date);         //mes atual + 11 seguintes.
    InicioPassado:=IncMonth(InicioFuturo,-11);   //11 meses anteriores + mes atual.

    //vendas dos ultimos 12 meses (QYVendas).
    Vendas:=ValoresMensais(DM,InicioPassado,12,
      'select extract(YEAR from VED_DTEMISSAO) as ANO, extract(MONTH from VED_DTEMISSAO) as MES, coalesce(sum(VED_VALORTOTAL),0) as VALOR '+
      'from VENDAS where VED_STATUS=''F'' and VED_ENTRADASAIDA=''S'' and VED_DTEMISSAO between :datainicial and :datafinal '+
      'group by 1, 2');

    //contas a receber em aberto nos proximos 12 meses, so as que vencem de hoje em diante (QYReceber).
    Receber:=ValoresMensais(DM,InicioFuturo,12,
      'select extract(YEAR from REE_DTVENCIMENTO) as ANO, extract(MONTH from REE_DTVENCIMENTO) as MES, coalesce(sum(REE_VALOR),0) as VALOR '+
      'from RECEBER where REE_STATUS=''A'' and REE_DTVENCIMENTO>=current_date and REE_DTVENCIMENTO between :datainicial and :datafinal '+
      'group by 1, 2');

    //contas recebidas x pagas nos ultimos 12 meses (QYReceberPagarMensais).
    Recebido:=ValoresMensais(DM,InicioPassado,12,
      'select extract(YEAR from REE_DTPAGAMENTO) as ANO, extract(MONTH from REE_DTPAGAMENTO) as MES, coalesce(sum(REE_VALORPAGO),0) as VALOR '+
      'from RECEBER where REE_STATUS=''B'' and REE_DTPAGAMENTO between :datainicial and :datafinal '+
      'group by 1, 2');
    Pago:=ValoresMensais(DM,InicioPassado,12,
      'select extract(YEAR from PAG_DTPAGAMENTO) as ANO, extract(MONTH from PAG_DTPAGAMENTO) as MES, coalesce(sum(PAG_VALORPAGO),0) as VALOR '+
      'from PAGAR where PAG_STATUS=''B'' and PAG_DTPAGAMENTO between :datainicial and :datafinal '+
      'group by 1, 2');

    //geral contas a receber e pagar (QYReceberPagarTotais).
    DM.Query1.Close;
    DM.Query1.SQL.Clear;
    DM.Query1.SQL.Add(
      'select '+
      '(select coalesce(sum(REE_VALOR),0) from RECEBER where REE_STATUS=''A'' and REE_DTVENCIMENTO>=current_date) as REE_VENCER, '+
      '(select coalesce(sum(REE_VALOR),0) from RECEBER where REE_STATUS=''A'' and REE_DTVENCIMENTO<current_date) as REE_VENCIDO, '+
      '(select coalesce(sum(PAG_VALOR),0) from PAGAR where PAG_STATUS=''A'' and PAG_DTVENCIMENTO>=current_date) as PAG_VENCER, '+
      '(select coalesce(sum(PAG_VALOR),0) from PAGAR where PAG_STATUS=''A'' and PAG_DTVENCIMENTO<current_date) as PAG_VENCIDO '+
      'from RDB$DATABASE');
    DM.Query1.Open;
    Totais:=TJSONArray.Create;
    Totais.Add(Total('A RECEBER EM DIA',  DM.Query1.FieldByName('REE_VENCER').AsFloat));
    Totais.Add(Total('A RECEBER ATRASADO',DM.Query1.FieldByName('REE_VENCIDO').AsFloat));
    Totais.Add(Total('A PAGAR EM DIA',    DM.Query1.FieldByName('PAG_VENCER').AsFloat));
    Totais.Add(Total('A PAGAR ATRASADO',  DM.Query1.FieldByName('PAG_VENCIDO').AsFloat));
    DM.Query1.Close;

    Dados:=TJSONObject.Create;
    Dados.AddPair('VENDAS', MesesJSON(InicioPassado,['VALOR'],[Vendas]));
    Dados.AddPair('RECEBER',MesesJSON(InicioFuturo,['VALOR'],[Receber]));
    Dados.AddPair('MENSAIS',MesesJSON(InicioPassado,['RECEBIDO','PAGO'],[Recebido,Pago]));
    Dados.AddPair('TOTAIS', Totais);

    Result:=TJSONObject.Create;
    Result.AddPair('erro','N');
    Result.AddPair('msg',Dados);
  except on ex:Exception do
    begin
      FormMain.Logar(PrefixLog+'(geral) '+ex.Message);
      Result:=TJSONObject.Create;
      Result.AddPair('erro','S');
      Result.AddPair('token','valido');
      Result.AddPair('msg',ex.Message);
    end;
  end;
end;

function Vendedor(DM: TDMFirenet; Req: THorseRequest): TJSONObject;
//PngBitBtn1Click do FormDashboard (aba Dashboard Vendedor).
var
  Dados, Meta: TJSONObject;
  Lista: TJSONArray;
  DataInicial, DataFinal: TDate;
  CodVendedor, VendUsuario, Dias: Integer;
  NomeVendedor, FiltroCliente, FiltroVenda, FiltroTele: String;
  TotalVendas, MetaValor, MetaAtingida: Double;

  procedure Classe(const Descricao, NomeCampo, Faixa: String);
  var Item: TJSONObject;
  begin
    Item:=TJSONObject.Create;
    Item.AddPair('DESCRICAO',Descricao);
    Item.AddPair('DIAS',Faixa);
    Item.AddPair('QTDE',TJSONNumber.Create(DM.Query1.FieldByName(NomeCampo).AsInteger));
    Lista.Add(Item);
  end;

begin
  Dados:=nil;
  try
    if (Campo(Req,'DATAINICIAL')='') or (Campo(Req,'DATAFINAL')='') then
    raise Exception.Create('Informe o período.');
    DataInicial:=Req.ContentFields.Field('DATAINICIAL').AsDate;
    DataFinal:=Req.ContentFields.Field('DATAFINAL').AsDate;
    if DataInicial>DataFinal then
    raise Exception.Create('A data inicial não pode ser maior que a data final.');

    //o usuario vendedor so ve o proprio vendedor; quem nao e vendedor escolhe (0 = todos).
    VendUsuario:=VendedorUsuario(DM,Req,NomeVendedor);
    if VendUsuario>0 then
    CodVendedor:=VendUsuario else
    begin
      CodVendedor:=SoNumeros(Campo(Req,'VENDEDOR'));
      NomeVendedor:='';
      if CodVendedor>0 then
      begin
        DM.Query1.Close;
        DM.Query1.SQL.Clear;
        DM.Query1.SQL.Add('select VEN_NOME from VENDEDORES where VEN_CODIGO=:codigo');
        DM.Query1.ParamByName('codigo').AsInteger:=CodVendedor;
        DM.Query1.Open;
        if DM.Query1.IsEmpty then
        raise Exception.Create('Vendedor '+CodVendedor.ToString+' não encontrado.');
        NomeVendedor:=DM.Query1.FieldByName('VEN_NOME').AsString;
        DM.Query1.Close;
      end;
    end;
    FormMain.Logar(PrefixLog+'(vendedor) '+CodVendedor.ToString);

    FiltroCliente:='';
    FiltroVenda:='';
    FiltroTele:='';
    if CodVendedor>0 then
    begin
      FiltroCliente:=' and CLI_VENDEDOR=:vendedor';
      FiltroVenda:=' and VED_VENDEDOR=:vendedor';
      FiltroTele:=' and TEV_VENDEDOR=:vendedor';
    end;

    Dados:=TJSONObject.Create;
    Dados.AddPair('VENDEDOR',TJSONNumber.Create(CodVendedor));
    Dados.AddPair('VEN_NOME',NomeVendedor);
    if VendUsuario>0 then Dados.AddPair('VENDEDORFIXO','S') else Dados.AddPair('VENDEDORFIXO','N');

    {$REGION 'Quantidade de clientes (cadastrados ate a data final)'}
    DM.Query1.Close;
    DM.Query1.SQL.Clear;
    DM.Query1.SQL.Add('select count(*) as QTDE from CLIENTES where CLI_DTCADASTRO<=:datafinal'+FiltroCliente);
    DM.Query1.ParamByName('datafinal').AsDate:=DataFinal;
    if CodVendedor>0 then DM.Query1.ParamByName('vendedor').AsInteger:=CodVendedor;
    DM.Query1.Open;
    Dados.AddPair('CLIENTES',TJSONNumber.Create(DM.Query1.FieldByName('QTDE').AsInteger));
    {$ENDREGION}

    {$REGION 'Quantidade e valor das vendas e clientes que compraram no periodo'}
    DM.Query1.Close;
    DM.Query1.SQL.Clear;
    DM.Query1.SQL.Add(
      'select count(*) as QTDE, coalesce(sum(VED_VALORTOTAL),0) as VALORTOTAL, count(distinct VED_CLIENTE) as CLIENTES from VENDAS '+
      'where VED_STATUS=''F'' and VED_ENTRADASAIDA=''S'' and VED_DTEMISSAO between :datainicial and :datafinal'+FiltroVenda);
    DM.Query1.ParamByName('datainicial').AsDate:=DataInicial;
    DM.Query1.ParamByName('datafinal').AsDate:=DataFinal;
    if CodVendedor>0 then DM.Query1.ParamByName('vendedor').AsInteger:=CodVendedor;
    DM.Query1.Open;
    Dados.AddPair('VENDAS',TJSONNumber.Create(DM.Query1.FieldByName('QTDE').AsInteger));
    Dados.AddPair('VALORVENDAS',TJSONNumber.Create(DM.Query1.FieldByName('VALORTOTAL').AsFloat));
    Dados.AddPair('COMPRARAM',TJSONNumber.Create(DM.Query1.FieldByName('CLIENTES').AsInteger));
    {$ENDREGION}

    {$REGION 'Clientes novos no periodo'}
    DM.Query1.Close;
    DM.Query1.SQL.Clear;
    DM.Query1.SQL.Add('select count(*) as QTDE from CLIENTES where CLI_DTCADASTRO between :datainicial and :datafinal'+FiltroCliente);
    DM.Query1.ParamByName('datainicial').AsDate:=DataInicial;
    DM.Query1.ParamByName('datafinal').AsDate:=DataFinal;
    if CodVendedor>0 then DM.Query1.ParamByName('vendedor').AsInteger:=CodVendedor;
    DM.Query1.Open;
    Dados.AddPair('NOVOS',TJSONNumber.Create(DM.Query1.FieldByName('QTDE').AsInteger));
    {$ENDREGION}

    {$REGION 'Classificacao dos clientes (pela ultima venda ate a data final)'}
    DM.Query1.Close;
    DM.Query1.SQL.Clear;
    DM.Query1.SQL.Add(
      'select '+
      'sum(iif(datediff(day, t.ULTIMAVENDA, :datafinal) between 0   and 60,  1, 0)) as ATIVOS, '+
      'sum(iif(datediff(day, t.ULTIMAVENDA, :datafinal) between 61  and 120, 1, 0)) as QUASEINATIVOS, '+
      'sum(iif(datediff(day, t.ULTIMAVENDA, :datafinal) between 121 and 180, 1, 0)) as INATIVOSRECENTE, '+
      'sum(iif(datediff(day, t.ULTIMAVENDA, :datafinal) between 181 and 360, 1, 0)) as INATIVOS, '+
      'sum(iif(datediff(day, t.ULTIMAVENDA, :datafinal) > 360, 1, 0)) as EXCLIENTES, '+
      'sum(iif(t.ULTIMAVENDA is null, 1, 0)) as NUNCACOMPRARAM '+
      'from (select CLI_CODIGO, '+
      '(select first(1) VED_DTEMISSAO from VENDAS where VED_CLIENTE=CLI_CODIGO and VED_STATUS=''F'' and VED_ENTRADASAIDA=''S'' '+
      'and VED_DTEMISSAO<=:datafinal order by VED_CODIGO desc) as ULTIMAVENDA '+
      'from CLIENTES where 1=1'+FiltroCliente+') t');
    DM.Query1.ParamByName('datafinal').AsDate:=DataFinal;
    if CodVendedor>0 then DM.Query1.ParamByName('vendedor').AsInteger:=CodVendedor;
    DM.Query1.Open;
    Lista:=TJSONArray.Create;
    Dados.AddPair('CLASSIFICACAO',Lista);
    Classe('ATIVOS',           'ATIVOS',          'ATÉ 60 DIAS');
    Classe('QUASE INATIVOS',   'QUASEINATIVOS',   '61 A 120 DIAS');
    Classe('INATIVOS RECENTES','INATIVOSRECENTE', '121 A 180 DIAS');
    Classe('INATIVOS',         'INATIVOS',        '181 A 360 DIAS');
    Classe('EX-CLIENTES',      'EXCLIENTES',      'MAIS DE 360 DIAS');
    Classe('NUNCA COMPRARAM',  'NUNCACOMPRARAM',  '');
    DM.Query1.Close;
    {$ENDREGION}

    {$REGION 'Meta (a ultima meta ativa do vendedor)'}
    if CodVendedor>0 then
    begin
      DM.Query1.Close;
      DM.Query1.SQL.Clear;
      DM.Query1.SQL.Add(
        'select first(1) MET_DTINICIO, MET_DTFIM, MET_METAVALOR from METAS '+
        'where MET_VENDEDOR=:vendedor and MET_STATUS=''A'' order by MET_CODIGO desc');
      DM.Query1.ParamByName('vendedor').AsInteger:=CodVendedor;
      DM.Query1.Open;
      if not DM.Query1.IsEmpty then
      begin
        Meta:=TJSONObject.Create;
        Dados.AddPair('META',Meta);
        MetaValor:=DM.Query1.FieldByName('MET_METAVALOR').AsFloat;
        Meta.AddPair('DTINICIO',FormatDateTime('yyyy-mm-dd',DM.Query1.FieldByName('MET_DTINICIO').AsDateTime));
        Meta.AddPair('DTFIM',FormatDateTime('yyyy-mm-dd',DM.Query1.FieldByName('MET_DTFIM').AsDateTime));
        Meta.AddPair('VALOR',TJSONNumber.Create(MetaValor));

        //vendas finalizadas do vendedor no periodo da meta.
        DM.Query2.Close;
        DM.Query2.SQL.Clear;
        DM.Query2.SQL.Add(
          'select coalesce(sum(VED_VALORTOTAL),0) as TOTALVENDAS from VENDAS '+
          'where VED_STATUS=''F'' and VED_ENTRADASAIDA=''S'' and VED_VENDEDOR=:vendedor and VED_DTEMISSAO between :datainicial and :datafinal');
        DM.Query2.ParamByName('vendedor').AsInteger:=CodVendedor;
        DM.Query2.ParamByName('datainicial').AsDate:=DM.Query1.FieldByName('MET_DTINICIO').AsDateTime;
        DM.Query2.ParamByName('datafinal').AsDate:=DM.Query1.FieldByName('MET_DTFIM').AsDateTime;
        DM.Query2.Open;
        TotalVendas:=DM.Query2.FieldByName('TOTALVENDAS').AsFloat;
        DM.Query2.Close;

        MetaAtingida:=0;
        if (TotalVendas>0) and (MetaValor>0) then
        MetaAtingida:=RoundTo((TotalVendas*100)/MetaValor,-2);
        Meta.AddPair('VENDAS',TJSONNumber.Create(TotalVendas));
        Meta.AddPair('PERCENTUAL',TJSONNumber.Create(MetaAtingida));

        //meta diaria: o que falta dividido pelos dias que restam (o ultimo dia conta como 1).
        if (Date>=DM.Query1.FieldByName('MET_DTINICIO').AsDateTime) and (Date<=DM.Query1.FieldByName('MET_DTFIM').AsDateTime) then
        begin
          Dias:=Max(DaysBetween(Date,DM.Query1.FieldByName('MET_DTFIM').AsDateTime),1);
          Meta.AddPair('DIAS',TJSONNumber.Create(Dias));
          Meta.AddPair('DIARIA',TJSONNumber.Create(Max(MetaValor-TotalVendas,0.0)/Dias));
        end else
        begin
          Meta.AddPair('DIAS',TJSONNumber.Create(0));
          Meta.AddPair('DIARIA',TJSONNull.Create);
        end;
      end;
      DM.Query1.Close;
    end;
    {$ENDREGION}

    {$REGION 'Atendimentos por via de contato (baixados no periodo)'}
    DM.Query1.Close;
    DM.Query1.SQL.Clear;
    DM.Query1.SQL.Add(
      'select TEV_VIA, coalesce(VIA_DESCRICAO,''SEM VIA'') as VIA_DESCRICAO, count(*) as QTDE from TELEVENDAS '+
      'left join VIAS on TEV_VIA=VIA_CODIGO where TEV_DATABAIXA between :datainicial and :datafinal'+FiltroTele+' '+
      'group by VIA_DESCRICAO, TEV_VIA order by VIA_DESCRICAO');
    DM.Query1.ParamByName('datainicial').AsDate:=DataInicial;
    DM.Query1.ParamByName('datafinal').AsDate:=DataFinal;
    if CodVendedor>0 then DM.Query1.ParamByName('vendedor').AsInteger:=CodVendedor;
    DM.Query1.Open;
    Dados.AddPair('VIAS',DM.Query1.ToJSONArray);
    DM.Query1.Close;
    {$ENDREGION}

    Result:=TJSONObject.Create;
    Result.AddPair('erro','N');
    Result.AddPair('msg',Dados);
  except on ex:Exception do
    begin
      FreeAndNil(Dados);
      FormMain.Logar(PrefixLog+'(vendedor) '+ex.Message);
      Result:=TJSONObject.Create;
      Result.AddPair('erro','S');
      Result.AddPair('token','valido');
      Result.AddPair('msg',ex.Message);
    end;
  end;
end;

function Inicio(DM: TDMFirenet; Req: THorseRequest): TJSONObject;
//numeros do dia e avisos da pagina inicial do Angus. Op livre: o que cada usuario ve sai daqui.
//  - quem tem a op geral do dashboard ve os numeros da empresa (vendas, contas a receber e a pagar) e os avisos dela;
//  - o usuario vendedor ve as proprias vendas, ligacoes e NF-e (mesmo sem a op geral);
//  - WhatsApp so aparece se a empresa ja tem conversas; consultas, so com o modulo clinica.
//Cada bloco tem o proprio try: tabela que a base nao tem (ou erro numa consulta) so tira aquele cartao e vai para o log.
var
  Dados: TJSONObject;
  Cartoes, Avisos: TJSONArray;
  FS: TFormatSettings;
  VendUsuario, Qtde: Integer;
  NomeVendedor: String;
  VeGeral: Boolean;
  Valor: Double;
  Validade: TDate;

  procedure Cartao(const Chave, Titulo: String; ValorCartao: Double; const Formato, Detalhe, Link: String);
  var Item: TJSONObject;
  begin
    Item:=TJSONObject.Create;
    Item.AddPair('CHAVE',Chave);
    Item.AddPair('TITULO',Titulo);
    Item.AddPair('VALOR',TJSONNumber.Create(ValorCartao));
    Item.AddPair('FORMATO',Formato); //moeda ou numero.
    Item.AddPair('DETALHE',Detalhe);
    Item.AddPair('LINK',Link);
    Cartoes.Add(Item);
  end;

  procedure Aviso(const Nivel, Texto, Link: String);
  var Item: TJSONObject;
  begin
    Item:=TJSONObject.Create;
    Item.AddPair('NIVEL',Nivel); //cor do PettAlert: red, orange ou blue.
    Item.AddPair('TEXTO',Texto);
    Item.AddPair('LINK',Link);
    Avisos.Add(Item);
  end;

  function Reais(V: Double): String;
  begin
    Result:='R$ '+FormatFloat('#,##0.00',V,FS);
  end;

  function Plural(N: Integer; const Um, Varios: String): String;
  begin
    if N=1 then Result:=N.ToString+' '+Um else Result:=N.ToString+' '+Varios;
  end;

  procedure Abrir(const SQL: String; ComVendedor: Boolean = False);
  begin
    DM.Query1.Close;
    DM.Query1.SQL.Clear;
    DM.Query1.SQL.Add(SQL);
    if ComVendedor then
    DM.Query1.ParamByName('vendedor').AsInteger:=VendUsuario;
    DM.Query1.Open;
  end;

  procedure Falhou(const Bloco: String; ex: Exception);
  begin
    FormMain.Logar(PrefixLog+'(inicio) '+Bloco+': '+ex.Message);
    DM.Query1.Close;
  end;

  function FiltroVendedor(const Campo: String): String;
  begin
    if VendUsuario>0 then Result:=' and '+Campo+'=:vendedor' else Result:='';
  end;

begin
  Dados:=nil;
  try
    FS:=TFormatSettings.Create('pt-BR');
    VendUsuario:=VendedorUsuario(DM,Req,NomeVendedor);
    VeGeral:=TemAcesso(Req,'firenet/dashboard','geral');
    FormMain.Logar(PrefixLog+'(inicio) vendedor '+VendUsuario.ToString+', geral '+BoolToStr(VeGeral,True));

    Dados:=TJSONObject.Create;
    Cartoes:=TJSONArray.Create;
    Avisos:=TJSONArray.Create;
    Dados.AddPair('VENDEDOR',TJSONNumber.Create(VendUsuario));
    Dados.AddPair('VEN_NOME',NomeVendedor);
    if VeGeral then Dados.AddPair('GERAL','S') else Dados.AddPair('GERAL','N');
    Dados.AddPair('CARTOES',Cartoes);
    Dados.AddPair('AVISOS',Avisos);

    {$REGION 'Vendas de hoje e do mes (finalizadas, como no dashboard)'}
    if VeGeral or (VendUsuario>0) then
    try
      DM.Query1.Close;
      DM.Query1.SQL.Clear;
      DM.Query1.SQL.Add(
        'select '+
        'sum(iif(VED_DTEMISSAO=current_date,1,0)) as QTDEHOJE, '+
        'coalesce(sum(iif(VED_DTEMISSAO=current_date,VED_VALORTOTAL,0)),0) as VALORHOJE, '+
        'count(*) as QTDEMES, coalesce(sum(VED_VALORTOTAL),0) as VALORMES '+
        'from VENDAS where VED_STATUS=''F'' and VED_ENTRADASAIDA=''S'' and VED_DTEMISSAO between :inicio and current_date'+FiltroVendedor('VED_VENDEDOR'));
      DM.Query1.ParamByName('inicio').AsDate:=StartOfTheMonth(Date);
      if VendUsuario>0 then DM.Query1.ParamByName('vendedor').AsInteger:=VendUsuario;
      DM.Query1.Open;
      Cartao('VENDASHOJE','Vendas hoje',DM.Query1.FieldByName('VALORHOJE').AsFloat,'moeda',
        Plural(DM.Query1.FieldByName('QTDEHOJE').AsInteger,'pedido finalizado','pedidos finalizados'),'/vendas');
      Cartao('VENDASMES','Vendas no mês',DM.Query1.FieldByName('VALORMES').AsFloat,'moeda',
        Plural(DM.Query1.FieldByName('QTDEMES').AsInteger,'pedido finalizado','pedidos finalizados'),'/vendas');
      DM.Query1.Close;
    except on ex:Exception do Falhou('vendas',ex); end;
    {$ENDREGION}

    {$REGION 'Contas a receber e a pagar (so com a op geral)'}
    if VeGeral then
    try
      Abrir(
        'select '+
        '(select count(*) from RECEBER where REE_STATUS=''A'' and REE_DTVENCIMENTO=current_date) as REEQTDEHOJE, '+
        '(select coalesce(sum(REE_VALOR),0) from RECEBER where REE_STATUS=''A'' and REE_DTVENCIMENTO=current_date) as REEHOJE, '+
        '(select count(*) from RECEBER where REE_STATUS=''A'' and REE_DTVENCIMENTO<current_date) as REEQTDEATRASO, '+
        '(select coalesce(sum(REE_VALOR),0) from RECEBER where REE_STATUS=''A'' and REE_DTVENCIMENTO<current_date) as REEATRASO, '+
        '(select count(*) from PAGAR where PAG_STATUS=''A'' and PAG_DTVENCIMENTO=current_date) as PAGQTDEHOJE, '+
        '(select coalesce(sum(PAG_VALOR),0) from PAGAR where PAG_STATUS=''A'' and PAG_DTVENCIMENTO=current_date) as PAGHOJE, '+
        '(select count(*) from PAGAR where PAG_STATUS=''A'' and PAG_DTVENCIMENTO<current_date) as PAGQTDEATRASO, '+
        '(select coalesce(sum(PAG_VALOR),0) from PAGAR where PAG_STATUS=''A'' and PAG_DTVENCIMENTO<current_date) as PAGATRASO '+
        'from RDB$DATABASE');
      Cartao('RECEBERHOJE','A receber hoje',DM.Query1.FieldByName('REEHOJE').AsFloat,'moeda',
        Plural(DM.Query1.FieldByName('REEQTDEHOJE').AsInteger,'conta vence hoje','contas vencem hoje'),'/receber');
      Cartao('RECEBERATRASADO','A receber atrasado',DM.Query1.FieldByName('REEATRASO').AsFloat,'moeda',
        Plural(DM.Query1.FieldByName('REEQTDEATRASO').AsInteger,'conta vencida','contas vencidas'),'/receber');
      Cartao('PAGARHOJE','A pagar hoje',DM.Query1.FieldByName('PAGHOJE').AsFloat,'moeda',
        Plural(DM.Query1.FieldByName('PAGQTDEHOJE').AsInteger,'conta vence hoje','contas vencem hoje'),'/pagar');
      Qtde:=DM.Query1.FieldByName('PAGQTDEATRASO').AsInteger;
      Valor:=DM.Query1.FieldByName('PAGATRASO').AsFloat;
      if Qtde>0 then
      Aviso('red',Plural(Qtde,'conta a pagar atrasada','contas a pagar atrasadas')+', no total de '+Reais(Valor)+'.','/pagar');
      DM.Query1.Close;
    except on ex:Exception do Falhou('financeiro',ex); end;
    {$ENDREGION}

    {$REGION 'Televendas: ligacoes para hoje (inclui as atrasadas)'}
    if VeGeral or (VendUsuario>0) then
    try
      Abrir(
        'select count(*) as QTDE, sum(iif(TEV_DATAPROX<current_date,1,0)) as ATRASADAS from TELEVENDAS '+
        'where TEV_STATUS=''A'' and TEV_DATAPROX<=current_date'+FiltroVendedor('TEV_VENDEDOR'),VendUsuario>0);
      Qtde:=DM.Query1.FieldByName('ATRASADAS').AsInteger;
      if (DM.Query1.FieldByName('QTDE').AsInteger>0) or (VendUsuario>0) then
      begin
        if Qtde>0 then
        Cartao('TELEVENDAS','Ligações para hoje',DM.Query1.FieldByName('QTDE').AsInteger,'numero',Plural(Qtde,'atrasada','atrasadas'),'/televendas') else
        Cartao('TELEVENDAS','Ligações para hoje',DM.Query1.FieldByName('QTDE').AsInteger,'numero','nenhuma atrasada','/televendas');
      end;
      DM.Query1.Close;
    except on ex:Exception do Falhou('televendas',ex); end;
    {$ENDREGION}

    {$REGION 'WhatsApp: conversas na fila e as do vendedor com mensagens novas'}
    try
      Abrir(
        'select count(*) as TOTAL, sum(iif(ZAC_STATUS=''A'',1,0)) as FILA, '+
        'sum(iif(ZAC_STATUS=''E'' and ZAC_VENDEDOR=:vendedor and ZAC_NAOLIDAS>0,1,0)) as MINHAS '+
        'from ZAPCONVERSAS',True);
      if DM.Query1.FieldByName('TOTAL').AsInteger>0 then
      begin
        Qtde:=DM.Query1.FieldByName('MINHAS').AsInteger;
        if VendUsuario>0 then
        Cartao('WHATSAPP','WhatsApp na fila',DM.Query1.FieldByName('FILA').AsInteger,'numero',
          Plural(Qtde,'conversa sua com mensagem nova','conversas suas com mensagens novas'),'/atendimentos') else
        Cartao('WHATSAPP','WhatsApp na fila',DM.Query1.FieldByName('FILA').AsInteger,'numero','conversas aguardando atendimento','/atendimentos');
      end;
      DM.Query1.Close;
    except on ex:Exception do Falhou('whatsapp',ex); end;
    {$ENDREGION}

    {$REGION 'Consultas de hoje (modulo clinica)'}
    try
      if EmpresaTemModulo(Req,MODULO_CLINICA) then
      begin
        Abrir('select count(*) as QTDE from CONSULTAS where COS_STATUS=''A'' and COS_DATAINICIO=current_date');
        Cartao('CONSULTAS','Consultas hoje',DM.Query1.FieldByName('QTDE').AsInteger,'numero','em aberto','/consultasagenda');
        DM.Query1.Close;
      end;
    except on ex:Exception do Falhou('consultas',ex); end;
    {$ENDREGION}

    {$REGION 'Avisos: certificado digital (op geral)'}
    if VeGeral then
    try
      Abrir('select CER_DTVALIDADE from CERTIFICADOS where CER_CODIGO=1');
      if (not DM.Query1.IsEmpty) and (not DM.Query1.FieldByName('CER_DTVALIDADE').IsNull) then
      begin
        Validade:=DM.Query1.FieldByName('CER_DTVALIDADE').AsDateTime;
        if Validade<Date then
        Aviso('red','O certificado digital venceu em '+FormatDateTime('dd/mm/yyyy',Validade)+'. Sem ele, as notas não são transmitidas.','/certificadodigital') else
        if Validade<=IncDay(Date,30) then
        Aviso('orange','O certificado digital vence em '+FormatDateTime('dd/mm/yyyy',Validade)+' ('+Plural(DaysBetween(Date,Validade),'dia','dias')+').','/certificadodigital');
      end;
      DM.Query1.Close;
    except on ex:Exception do Falhou('certificado',ex); end;
    {$ENDREGION}

    {$REGION 'Avisos: NF-e pendentes (do vendedor, para o usuario vendedor)'}
    if VeGeral or (VendUsuario>0) then
    try
      Abrir(
        'select '+
        'sum(iif(coalesce(NFE_PROTOCOLO,'''')<>'''',1,0)) as AUTORIZADAS, '+
        'sum(iif(coalesce(NFE_PROTOCOLO,'''')='''' and NFE_DTEMISSAO<current_date,1,0)) as PARADAS '+
        'from NFE where NFE_STATUS=''A'''+FiltroVendedor('NFE_VENDEDOR'),VendUsuario>0);
      Qtde:=DM.Query1.FieldByName('AUTORIZADAS').AsInteger;
      if Qtde>0 then
      Aviso('orange',Plural(Qtde,'NF-e autorizada aguardando a finalização','NF-e autorizadas aguardando a finalização')+' (estoque e contas a receber ainda não lançados).','/nfes');
      Qtde:=DM.Query1.FieldByName('PARADAS').AsInteger;
      if Qtde>0 then
      Aviso('blue',Qtde.ToString+' NF-e em aberto de dias anteriores, sem transmissão.','/nfes');
      DM.Query1.Close;
    except on ex:Exception do Falhou('nfe',ex); end;
    {$ENDREGION}

    Result:=TJSONObject.Create;
    Result.AddPair('erro','N');
    Result.AddPair('msg',Dados);
  except on ex:Exception do
    begin
      FreeAndNil(Dados);
      FormMain.Logar(PrefixLog+'(inicio) '+ex.Message);
      Result:=TJSONObject.Create;
      Result.AddPair('erro','S');
      Result.AddPair('token','valido');
      Result.AddPair('msg',ex.Message);
    end;
  end;
end;

end.
