//Atualizacoes:
//2026.12.07 - Criada: DRE gerencial (FormDre do Firenet): op calcular (as linhas do demonstrativo) e op relatorio (DreFast em PDF).
unit Firenet.Dre;

//##############################################################################
// Mesmo calculo do BitBtn1Click do FormDre. Campos da requisicao:            //
// DATAINICIAL/DATAFINAL (aaaa-mm-dd); filtros das vendas PRODUTO, GRUPO,     //
// FAMILIA, MARCA e FORNECEDOR; DESPESASPOR (0 nao considerar, 1 data de      //
// pagamento, 2 vencimento, 3 emissao), DESPESA, AGRUPADOR, SEMCOMPRAS (S/N); //
// FINANCEIRO (S/N); percentuais ICMS, PIS, COFINS, CUSTOFIXO, IRPJ e CSLL    //
// (vazio = nao informado). Devolve LINHAS [{DESCRICAO, TIPO, VALOR,          //
// PERCENTUAL}] e FILTROS (o texto da impressao). Tipos: T total, L linha do  //
// demonstrativo, G agrupador, D detalhe, M margem (so o percentual).         //
// O relatorio recalcula e usa a mesma grade (TClientDataSet) no DreFast.     //
//##############################################################################

interface

uses Horse, System.JSON, System.SysUtils, Datasnap.DBClient, DataSet.Serialize, Main, DataModFirenet;

procedure RegistrarRotas;
procedure VerificarOperacao(Req: THorseRequest; Res: THorseResponse; Next: TProc);

function Calcular(DM: TDMFirenet; Req: THorseRequest): TJSONObject;
function Relatorio(DM: TDMFirenet; Req: THorseRequest): TJSONObject;

const
  PrefixLog='FIRENET.DRE: ';

implementation
uses System.Classes, System.StrUtils, Data.DB, FireDAC.Comp.Client, frxClass, Acessos, Funcoes, DreFast;

function CalcularDre(DM: TDMFirenet; Req: THorseRequest; out Filtros: String): TClientDataSet; forward;

procedure RegistrarRotas;
begin
  THorse.AddCallback(FormMain.Privado()).Post('/firenet/dre', VerificarOperacao);
  //controle de acessos (Acessos.pas).
  RegistrarFuncao('firenet/dre','calcular', 'DRE','Calcular');
  RegistrarFuncao('firenet/dre','relatorio','DRE','Imprimir');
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

      if Operacao='calcular'  then Res.Send( Calcular(DM,Req)  ).Status(200) else
      if Operacao='relatorio' then Res.Send( Relatorio(DM,Req) ).Status(200) else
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

function Calcular(DM: TDMFirenet; Req: THorseRequest): TJSONObject;
var
  CDS: TClientDataSet;
  Filtros: String;
  Dados: TJSONObject;
begin
  CDS:=nil;
  try
    FormMain.Logar(PrefixLog+'(calcular)');
    CDS:=CalcularDre(DM,Req,Filtros);
    Dados:=TJSONObject.Create;
    Dados.AddPair('LINHAS',CDS.ToJSONArray);
    Dados.AddPair('FILTROS',Filtros);
    Result:=TJSONObject.Create;
    Result.AddPair('erro','N');
    Result.AddPair('msg',Dados);
  except on ex:Exception do
    begin
      FormMain.Logar(PrefixLog+'(calcular) '+ex.Message);
      Result:=TJSONObject.Create;
      Result.AddPair('erro','S');
      Result.AddPair('token','valido');
      Result.AddPair('msg',ex.Message);
    end;
  end;
  CDS.Free;
end;

function Relatorio(DM: TDMFirenet; Req: THorseRequest): TJSONObject;
//BitBtn3Click do FormDre: o frxReport1 do DreFast com a grade do DRE e os filtros usados.
var
  CDS: TClientDataSet;
  Filtros: String;
  Form: TFormDreFast;
  Memo: TfrxMemoView;
  Usuario: TJSONObject;
begin
  CDS:=nil;
  Form:=nil;
  Usuario:=nil;
  try
    FormMain.Logar(PrefixLog+'(relatorio)');
    CDS:=CalcularDre(DM,Req,Filtros);
    Usuario:=GetUserFromToken(Req);

    DM.TBEmpresa.Close;
    DM.TBEmpresa.ParamByName('codigo').AsInteger:=1;
    DM.TBEmpresa.Open;

    Form:=TFormDreFast.Create(nil);
    Form.frxDBDataset1.DataSet:=CDS;
    Form.frxReport1.Variables['TITULO']:=QuotedStr('DRE - Demonstrativo do Resultado do Exercício');
    Form.frxReport1.Variables['USUARIO']:=QuotedStr(Usuario.GetValue<String>('USU_APELIDO',''));
    Form.frxReport1.Variables['HEADER1']:=QuotedStr(DM.TBEmpresaEMP_NOME.Value);
    Form.frxReport1.Variables['HEADER2']:=QuotedStr(DM.TBEmpresaEMP_FONE1.Value+' - '+DM.TBEmpresaEMP_EMAIL.Value);
    Form.frxReport1.Variables['HEADER3']:=QuotedStr(DM.TBEmpresaEMP_CNPJ.Value);
    Memo:=Form.frxReport1.FindObject('MemoFiltros') as TfrxMemoView;
    if Memo<>nil then
    begin
      Memo.AllowExpressions:=False;
      Memo.Text:=Filtros;
    end;
    CarregarLogoSVGFast(DM,Form.frxReport1);
    CDS.First;

    Result:=TJSONObject.Create;
    Result.AddPair('erro','N');
    Result.AddPair('msg',ExportarRelatorioBase64(Form.frxReport1,Form.frxPDFExport1));
  except on ex:Exception do
    begin
      FormMain.Logar(PrefixLog+'(relatorio) '+ex.Message);
      Result:=TJSONObject.Create;
      Result.AddPair('erro','S');
      Result.AddPair('token','valido');
      Result.AddPair('msg',ex.Message);
    end;
  end;
  FreeAndNil(Form);
  CDS.Free;
  FreeAndNil(Usuario); //o GetUserFromToken cria um objeto novo a cada chamada.
end;

//###### AUXILIARES #######

function Campo(Req: THorseRequest; const Nome: String): String;
begin
  Result:=Trim(Req.ContentFields.Field(Nome).AsString);
end;

function Codigo(Req: THorseRequest; const Nome: String): Integer;
begin
  Result:=StrToIntDef(Campo(Req,Nome),0);
end;

function Porcentagem(const Texto: String): Extended;
//aceita virgula ou ponto como separador decimal; vazio = 0.
var FS: TFormatSettings;
begin
  FS:=TFormatSettings.Invariant;
  Result:=StrToFloatDef(StringReplace(Trim(Texto),',','.',[rfReplaceAll]),0,FS);
end;

function Descricao(DM: TDMFirenet; const SQL: String; Codigo: Integer): String;
//nome do registro para o texto dos filtros (SQL com o parametro :codigo).
begin
  DM.Query1.Close;
  DM.Query1.SQL.Text:=SQL;
  DM.Query1.ParamByName('codigo').AsInteger:=Codigo;
  DM.Query1.Open;
  Result:=DM.Query1.Fields[0].AsString;
  DM.Query1.Close;
end;

function CalcularDre(DM: TDMFirenet; Req: THorseRequest; out Filtros: String): TClientDataSet;
//BitBtn1Click do FormDre. Devolve a grade (o chamador libera).
const
  Considerar: array[0..3] of String=('NÃO CONSIDERAR','DATA DE PAGAMENTO','DATA DE VENCIMENTO','DATA DE EMISSÃO');
var
  CDS: TClientDataSet;
  Q: TFDQuery;
  DataInicial, DataFinal: TDate;
  Produto, Grupo, Familia, Marca, Fornecedor, Despesa, AgrupadorFiltro, DespesasPor, Agrupador: Integer;
  SemCompras, Financeiro: Boolean;
  FiltroVendas, FiltroPagar, PercIcms, PercPis, PercCofins, PercCustoFixo, PercIrpj, PercCsll: String;
  ReceitaBruta, Devolucao, Base, ICMS, PIS, COFINS, ISS, CMV, ReceitaLiquida, LucroBruto, CustoFixo,
  Despesas, ResultadoOperacional, JurosPagos, DescontosObtidos, JurosRecebidos, DescontosConcedidos,
  DespesasFinanceiras, ReceitasFinanceiras, ResultadoAntesIR, IRPJ, CSLL, LucroLiquido, Subtotal: Extended;
  LinhaAgrupador: TBookmark;

  procedure AdicionarLinha(const Texto, Tipo: String; Valor: Extended);
  begin
    CDS.Append;
    CDS.FieldByName('DESCRICAO').AsString:=Texto;
    CDS.FieldByName('TIPO').AsString:=Tipo;
    CDS.FieldByName('VALOR').AsFloat:=Decimais(Valor,2);
    if ReceitaBruta<>0 then
    CDS.FieldByName('PERCENTUAL').AsFloat:=Decimais((Valor*100)/ReceitaBruta,2);
    CDS.Post;
  end;

  procedure AdicionarMargem(const Texto: String; Percentual: Extended);
  begin
    CDS.Append;
    CDS.FieldByName('DESCRICAO').AsString:=Texto;
    CDS.FieldByName('TIPO').AsString:='M';
    CDS.FieldByName('PERCENTUAL').AsFloat:=Decimais(Percentual,2);
    CDS.Post;
  end;

  procedure FecharAgrupador;
  begin
    if LinhaAgrupador=nil then Exit;
    CDS.GotoBookmark(LinhaAgrupador);
    CDS.Edit;
    CDS.FieldByName('VALOR').AsFloat:=Decimais(Subtotal,2);
    if ReceitaBruta<>0 then
    CDS.FieldByName('PERCENTUAL').AsFloat:=Decimais((Subtotal*100)/ReceitaBruta,2);
    CDS.Post;
    CDS.FreeBookmark(LinhaAgrupador);
    LinhaAgrupador:=nil;
    CDS.Last;
  end;

  function Perc(const Texto: String): String;
  begin
    if Texto<>'' then Result:=' ('+Texto+'%)' else Result:='';
  end;

begin
  {$REGION 'parametros e validacoes'}
  if Campo(Req,'DATAINICIAL')='' then raise Exception.Create('Data inicial inválida.');
  if Campo(Req,'DATAFINAL')='' then raise Exception.Create('Data final inválida.');
  DataInicial:=Req.ContentFields.Field('DATAINICIAL').AsDate;
  DataFinal:=Req.ContentFields.Field('DATAFINAL').AsDate;
  if DataInicial>DataFinal then
  raise Exception.Create('A data inicial não pode ser maior que a data final.');
  Produto        :=Codigo(Req,'PRODUTO');
  Grupo          :=Codigo(Req,'GRUPO');
  Familia        :=Codigo(Req,'FAMILIA');
  Marca          :=Codigo(Req,'MARCA');
  Fornecedor     :=Codigo(Req,'FORNECEDOR');
  DespesasPor    :=Codigo(Req,'DESPESASPOR');
  if (DespesasPor<0) or (DespesasPor>3) then DespesasPor:=0;
  Despesa        :=Codigo(Req,'DESPESA');
  AgrupadorFiltro:=Codigo(Req,'AGRUPADOR');
  SemCompras     :=UpperCase(Campo(Req,'SEMCOMPRAS'))='S';
  Financeiro     :=UpperCase(Campo(Req,'FINANCEIRO'))='S';
  PercIcms       :=Campo(Req,'ICMS');
  PercPis        :=Campo(Req,'PIS');
  PercCofins     :=Campo(Req,'COFINS');
  PercCustoFixo  :=Campo(Req,'CUSTOFIXO');
  PercIrpj       :=Campo(Req,'IRPJ');
  PercCsll       :=Campo(Req,'CSLL');
  {$ENDREGION}

  CDS:=TClientDataSet.Create(nil);
  Q:=TFDQuery.Create(nil);
  try
    CDS.FieldDefs.Add('DESCRICAO',ftString,150);
    CDS.FieldDefs.Add('TIPO',ftString,1);
    CDS.FieldDefs.Add('VALOR',ftFloat);
    CDS.FieldDefs.Add('PERCENTUAL',ftFloat);
    CDS.CreateDataSet;
    TFloatField(CDS.FieldByName('VALOR')).DisplayFormat:='#,##0.00';
    TFloatField(CDS.FieldByName('PERCENTUAL')).DisplayFormat:='#,##0.00';
    Q.Connection:=DM.FDConnection1;

    {$REGION 'filtros usados (impressao)'}
    Filtros:='Período: '+FormatDateTime('dd/mm/yyyy',DataInicial)+' a '+FormatDateTime('dd/mm/yyyy',DataFinal);
    if Produto<>0 then Filtros:=Filtros+'   Produto: '+Produto.ToString+' - '+Descricao(DM,'select PRO_NOME from PRODUTOS where PRO_CODIGO=:codigo',Produto);
    if Grupo<>0 then Filtros:=Filtros+'   Grupo: '+Grupo.ToString+' - '+Descricao(DM,'select GRU_DESCRICAO from GRUPOS where GRU_CODIGO=:codigo',Grupo);
    if Familia<>0 then Filtros:=Filtros+'   Família: '+Familia.ToString+' - '+Descricao(DM,'select FAM_DESCRICAO from FAMILIAS where FAM_CODIGO=:codigo',Familia);
    if Marca<>0 then Filtros:=Filtros+'   Marca: '+Marca.ToString+' - '+Descricao(DM,'select MAR_DESCRICAO from MARCAS where MAR_CODIGO=:codigo',Marca);
    if Fornecedor<>0 then Filtros:=Filtros+'   Fornecedor: '+Fornecedor.ToString+' - '+Descricao(DM,'select FOR_NOME from FORNECEDORES where FOR_CODIGO=:codigo',Fornecedor);
    Filtros:=Filtros+sLineBreak+'Despesas do contas a pagar: '+Considerar[DespesasPor];
    if DespesasPor>0 then
    begin
      if Despesa<>0 then Filtros:=Filtros+'   Despesa: '+Despesa.ToString+' - '+Descricao(DM,'select DES_DESCRICAO from DESPESAS where DES_CODIGO=:codigo',Despesa);
      if AgrupadorFiltro<>0 then Filtros:=Filtros+'   Agrupador: '+AgrupadorFiltro.ToString+' - '+Descricao(DM,'select AGR_DESCRICAO from AGRUPADORES where AGR_CODIGO=:codigo',AgrupadorFiltro);
      if SemCompras then Filtros:=Filtros+'   (sem as contas geradas pelas compras)';
    end;
    if Financeiro then
    Filtros:=Filtros+sLineBreak+'Inclui juros, multas e descontos das contas pagas e recebidas no período.';
    {$ENDREGION}

    {$REGION 'vendas e devolucoes de clientes'}
    //vendas: finalizadas, de saida e sem natureza de devolucao (a devolucao ao fornecedor nao e receita).
    //devolucoes: finalizadas, de entrada e com natureza de devolucao. diminuem a receita, os impostos e o CMV.
    //os itens seguem o CalcularTotaisVenda: so os que compoem o total. VEI_VALORTOTAL ja tem o desconto.
    FiltroVendas:='';
    if Produto<>0 then FiltroVendas:=FiltroVendas+' and VEI_PRODUTO=:produto';
    if Grupo<>0 then FiltroVendas:=FiltroVendas+' and PRO_GRUPO=:grupo';
    if Familia<>0 then FiltroVendas:=FiltroVendas+' and PRO_FAMILIA=:familia';
    if Marca<>0 then FiltroVendas:=FiltroVendas+' and PRO_MARCA=:marca';
    if Fornecedor<>0 then FiltroVendas:=FiltroVendas+' and PRO_FORNECEDOR=:fornecedor';
    Q.SQL.Text:=
      'select '+
      'coalesce(sum(iif(VED_ENTRADASAIDA=''S'',VEI_VALORTOTAL,0)),0) as RECEITA, '+
      'coalesce(sum(iif(VED_ENTRADASAIDA=''E'',VEI_VALORTOTAL,0)),0) as DEVOLUCAO, '+
      'coalesce(sum(iif(VED_ENTRADASAIDA=''S'',1,-1)*coalesce(VEI_VALORICMS,0)),0) as ICMS, '+
      'coalesce(sum(iif(VED_ENTRADASAIDA=''S'',1,-1)*coalesce(VEI_VALORPIS,0)),0) as PIS, '+
      'coalesce(sum(iif(VED_ENTRADASAIDA=''S'',1,-1)*coalesce(VEI_VALORCOFINS,0)),0) as COFINS, '+
      'coalesce(sum(iif(VED_ENTRADASAIDA=''S'',1,-1)*coalesce(VEI_VALORISS,0)),0) as ISS, '+
      'coalesce(sum(iif(VED_ENTRADASAIDA=''S'',1,-1)*coalesce(VEI_PRECOCUSTOTOTAL,0)),0) as CMV '+
      'from VENDASITENS '+
      'inner join VENDAS on VED_CODIGO=VEI_VENDA '+
      'left join NATUREZAS on NAT_CODIGO=VED_CFOP '+
      'left join PRODUTOS on PRO_CODIGO=VEI_PRODUTO '+
      'where VED_STATUS=''F'' '+
      'and VED_DTEMISSAO between :datainicial and :datafinal '+
      'and coalesce(VEI_COMPOETOTAL,''S'')=''S'' '+
      'and ((VED_ENTRADASAIDA=''S'' and coalesce(NAT_DEVOLUCAO,''N'')<>''S'') or '+
      '(VED_ENTRADASAIDA=''E'' and NAT_DEVOLUCAO=''S''))'+FiltroVendas;
    Q.ParamByName('datainicial').AsDate:=DataInicial;
    Q.ParamByName('datafinal').AsDate:=DataFinal;
    if Produto<>0 then Q.ParamByName('produto').AsInteger:=Produto;
    if Grupo<>0 then Q.ParamByName('grupo').AsInteger:=Grupo;
    if Familia<>0 then Q.ParamByName('familia').AsInteger:=Familia;
    if Marca<>0 then Q.ParamByName('marca').AsInteger:=Marca;
    if Fornecedor<>0 then Q.ParamByName('fornecedor').AsInteger:=Fornecedor;
    Q.Open;
    ReceitaBruta:=Q.FieldByName('RECEITA').AsExtended;
    Devolucao   :=Q.FieldByName('DEVOLUCAO').AsExtended;
    ICMS        :=Q.FieldByName('ICMS').AsExtended;
    PIS         :=Q.FieldByName('PIS').AsExtended;
    COFINS      :=Q.FieldByName('COFINS').AsExtended;
    ISS         :=Q.FieldByName('ISS').AsExtended;
    CMV         :=Q.FieldByName('CMV').AsExtended;
    Q.Close;

    //base dos percentuais: vendas menos devolucoes. percentual informado substitui o valor calculado nas vendas.
    Base:=ReceitaBruta-Devolucao;
    if PercIcms<>'' then ICMS:=Decimais((Base*Porcentagem(PercIcms))/100,2);
    if PercPis<>'' then PIS:=Decimais((Base*Porcentagem(PercPis))/100,2);
    if PercCofins<>'' then COFINS:=Decimais((Base*Porcentagem(PercCofins))/100,2);
    {$ENDREGION}

    {$REGION 'despesas do contas a pagar'}
    //o valor da despesa e o PAG_VALOR (a parcela). juros, multa e desconto ficam no resultado financeiro.
    Despesas:=0;
    FiltroPagar:='';
    if Despesa<>0 then FiltroPagar:=FiltroPagar+' and PAG_DESPESA=:despesa';
    if AgrupadorFiltro<>0 then FiltroPagar:=FiltroPagar+' and DES_AGRUPADOR=:agrupador';
    if DespesasPor>0 then
    begin
      Q.SQL.Text:=
        'select coalesce(AGR_CODIGO,0) as AGRUPADOR, coalesce(AGR_DESCRICAO,''SEM AGRUPADOR'') as AGRUPADORDESC, '+
        'PAG_DESPESA as DESPESA, coalesce(DES_DESCRICAO,''SEM DESPESA'') as DESPESADESC, '+
        'coalesce(sum(PAG_VALOR),0) as VALOR '+
        'from PAGAR '+
        'left join DESPESAS on DES_CODIGO=PAG_DESPESA '+
        'left join AGRUPADORES on AGR_CODIGO=DES_AGRUPADOR ';
      case DespesasPor of
        1: Q.SQL.Add('where PAG_STATUS=''B'' and PAG_DTPAGAMENTO between :datainicial and :datafinal');
        2: Q.SQL.Add('where PAG_STATUS<>''C'' and PAG_DTVENCIMENTO between :datainicial and :datafinal');
        3: Q.SQL.Add('where PAG_STATUS<>''C'' and PAG_DTEMISSAO between :datainicial and :datafinal');
      end;
      Q.SQL.Add(FiltroPagar);
      //as compras geram o contas a pagar com esta descricao (ComprasFinalizar.GerarPagar do Firenet).
      if SemCompras then
      Q.SQL.Add('and coalesce(PAG_DESCRICAO,'''')<>''LANCAMENTO AUTOMATICO COMPRAS''');
      Q.SQL.Add('group by 1, 2, 3, 4 order by 2, 1, 4');
      Q.ParamByName('datainicial').AsDate:=DataInicial;
      Q.ParamByName('datafinal').AsDate:=DataFinal;
      if Despesa<>0 then Q.ParamByName('despesa').AsInteger:=Despesa;
      if AgrupadorFiltro<>0 then Q.ParamByName('agrupador').AsInteger:=AgrupadorFiltro;
      Q.Open;
      while not Q.Eof do
      begin
        Despesas:=Despesas+Q.FieldByName('VALOR').AsExtended;
        Q.Next;
      end;
    end;
    {$ENDREGION}

    {$REGION 'resultado financeiro'}
    //contas baixadas no periodo: juros e multas pagos e descontos concedidos sao despesas financeiras;
    //juros, multas e acrescimos recebidos e descontos obtidos sao receitas financeiras.
    JurosPagos:=0;
    DescontosObtidos:=0;
    JurosRecebidos:=0;
    DescontosConcedidos:=0;
    if Financeiro then
    begin
      DM.Query1.Close;
      DM.Query1.SQL.Text:=
        'select coalesce(sum(coalesce(PAG_JUROSPAGO,0)+coalesce(PAG_MULTAPAGO,0)),0) as JUROS, '+
        'coalesce(sum(PAG_DESCVALOR),0) as DESCONTOS '+
        'from PAGAR '+
        'left join DESPESAS on DES_CODIGO=PAG_DESPESA '+
        'where PAG_STATUS=''B'' and PAG_DTPAGAMENTO between :datainicial and :datafinal'+FiltroPagar;
      DM.Query1.ParamByName('datainicial').AsDate:=DataInicial;
      DM.Query1.ParamByName('datafinal').AsDate:=DataFinal;
      if Despesa<>0 then DM.Query1.ParamByName('despesa').AsInteger:=Despesa;
      if AgrupadorFiltro<>0 then DM.Query1.ParamByName('agrupador').AsInteger:=AgrupadorFiltro;
      DM.Query1.Open;
      JurosPagos      :=DM.Query1.FieldByName('JUROS').AsExtended;
      DescontosObtidos:=DM.Query1.FieldByName('DESCONTOS').AsExtended;
      DM.Query1.Close;

      DM.Query1.SQL.Text:=
        'select coalesce(sum(coalesce(REE_JUROSPAGO,0)+coalesce(REE_MULTAPAGO,0)+coalesce(REE_ACRESCIMOVALOR,0)),0) as JUROS, '+
        'coalesce(sum(REE_DESCVALOR),0) as DESCONTOS '+
        'from RECEBER '+
        'where REE_STATUS=''B'' and REE_DTPAGAMENTO between :datainicial and :datafinal';
      DM.Query1.ParamByName('datainicial').AsDate:=DataInicial;
      DM.Query1.ParamByName('datafinal').AsDate:=DataFinal;
      DM.Query1.Open;
      JurosRecebidos     :=DM.Query1.FieldByName('JUROS').AsExtended;
      DescontosConcedidos:=DM.Query1.FieldByName('DESCONTOS').AsExtended;
      DM.Query1.Close;
    end;
    DespesasFinanceiras:=JurosPagos+DescontosConcedidos;
    ReceitasFinanceiras:=JurosRecebidos+DescontosObtidos;
    {$ENDREGION}

    {$REGION 'calculo do DRE'}
    ReceitaLiquida      :=ReceitaBruta-Devolucao-ICMS-PIS-COFINS-ISS;
    LucroBruto          :=ReceitaLiquida-CMV;
    CustoFixo           :=Decimais((Base*Porcentagem(PercCustoFixo))/100,2);
    ResultadoOperacional:=LucroBruto-CustoFixo-Despesas;
    ResultadoAntesIR    :=ResultadoOperacional-DespesasFinanceiras+ReceitasFinanceiras;
    IRPJ                :=Decimais((Base*Porcentagem(PercIrpj))/100,2);
    CSLL                :=Decimais((Base*Porcentagem(PercCsll))/100,2);
    LucroLiquido        :=ResultadoAntesIR-IRPJ-CSLL;
    {$ENDREGION}

    {$REGION 'grade'}
    AdicionarLinha('RECEITA BRUTA DE VENDAS','T',ReceitaBruta);
    AdicionarLinha('(-) Devoluções de vendas','L',Devolucao);
    AdicionarLinha('(-) ICMS'+Perc(PercIcms),'L',ICMS);
    AdicionarLinha('(-) PIS'+Perc(PercPis),'L',PIS);
    AdicionarLinha('(-) COFINS'+Perc(PercCofins),'L',COFINS);
    if ISS<>0 then
    AdicionarLinha('(-) ISS','L',ISS);
    AdicionarLinha('(=) RECEITA LÍQUIDA','T',ReceitaLiquida);
    AdicionarLinha('(-) Custo das mercadorias vendidas (CMV)','L',CMV);
    AdicionarLinha('(=) LUCRO BRUTO','T',LucroBruto);
    if ReceitaLiquida<>0 then
    AdicionarMargem('      Margem bruta sobre a receita líquida',(LucroBruto*100)/ReceitaLiquida);
    AdicionarLinha('(-) Custo fixo rateado'+Perc(PercCustoFixo),'L',CustoFixo);
    if DespesasPor>0 then
    begin
      AdicionarLinha('(-) Despesas ('+LowerCase(Considerar[DespesasPor])+')','L',Despesas);
      //agrupadores com o subtotal e as despesas de cada um.
      Agrupador:=-1;
      Subtotal:=0;
      LinhaAgrupador:=nil;
      Q.First;
      while not Q.Eof do
      begin
        if Q.FieldByName('AGRUPADOR').AsInteger<>Agrupador then
        begin
          FecharAgrupador;
          Agrupador:=Q.FieldByName('AGRUPADOR').AsInteger;
          Subtotal:=0;
          AdicionarLinha('      '+Q.FieldByName('AGRUPADORDESC').AsString,'G',0);
          LinhaAgrupador:=CDS.GetBookmark;
        end;
        AdicionarLinha('            '+Q.FieldByName('DESPESADESC').AsString,'D',Q.FieldByName('VALOR').AsExtended);
        Subtotal:=Subtotal+Q.FieldByName('VALOR').AsExtended;
        Q.Next;
      end;
      FecharAgrupador;
      Q.Close;
    end;
    AdicionarLinha('(=) RESULTADO OPERACIONAL','T',ResultadoOperacional);
    if Financeiro then
    begin
      AdicionarLinha('(-) Despesas financeiras','L',DespesasFinanceiras);
      AdicionarLinha('      Juros e multas pagos','D',JurosPagos);
      AdicionarLinha('      Descontos concedidos','D',DescontosConcedidos);
      AdicionarLinha('(+) Receitas financeiras','L',ReceitasFinanceiras);
      AdicionarLinha('      Juros, multas e acréscimos recebidos','D',JurosRecebidos);
      AdicionarLinha('      Descontos obtidos','D',DescontosObtidos);
    end;
    AdicionarLinha('(=) RESULTADO ANTES DO IRPJ E DA CSLL','T',ResultadoAntesIR);
    AdicionarLinha('(-) IRPJ'+Perc(PercIrpj),'L',IRPJ);
    AdicionarLinha('(-) CSLL'+Perc(PercCsll),'L',CSLL);
    AdicionarLinha('(=) LUCRO LÍQUIDO','T',LucroLiquido);
    if ReceitaBruta<>0 then
    AdicionarMargem('      Margem líquida sobre a receita bruta',(LucroLiquido*100)/ReceitaBruta);
    CDS.First;
    {$ENDREGION}

    Result:=CDS;
  except
    CDS.Free;
    Q.Free;
    raise;
  end;
  Q.Free;
end;

end.
