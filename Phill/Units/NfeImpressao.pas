//Atualizacoes:
//2026.12.03 - Criada: impressao, relatorios e arquivos do FormNfe do Firenet para o Angus (rota firenet/nfes).
//             DANFE (GerarDANFEFast do FormNfe, frxReport1 do NfeFast), relatorios rel01..rel08 (BitBtn1Click do NfeRel), arquivos
//             XML da NF-e (lista e download), ZIP dos XMLs da NF-e (SalvarZIPXMLsComo1Click) e ZIP dos XMLs do mes (FormZiparDFE, so NF-e).
//2026.12.04 - DANFE: IE ST e nome fantasia pela TBAliquotas e TBClientes do DM (os campos ja existiam), no lugar das queries proprias.
//2026.12.07 - ZipPeriodo saiu para a unit ZiparDFE (NFe, NFCe, NFSe, CTe e MDFe, como o FormZiparDFE do Firenet).
unit NfeImpressao;

//##############################################################################
// Os XMLs ficam no Phill, em PASTA_EMPRESAS\<EMP_CODIGO do Angus>\nfes\<ano>\  //
// <mes com 2 digitos> (PastaNfe do NfeComum), no lugar do PAR_REPOSITORIONFE. //
// Os nomes dos arquivos sao os do Firenet: <chave>-procNFe.xml,               //
// <chave>-procCCe..., <chave>-procCancNFe..., <chave>-procInutNFe...          //
// Tudo volta para o Angus em base64 (PDF, XML e ZIP).                         //
//##############################################################################

interface

uses System.SysUtils, System.JSON, Horse, DataModFirenet;

function Danfe(DM: TDMFirenet; Req: THorseRequest): TJSONObject;
function PDFDanfe(DM: TDMFirenet; NFE_CODIGO: Integer): String;
function Relatorio(DM: TDMFirenet; Req: THorseRequest; Numero: Integer): TJSONObject;
function NumeroRelatorio(const Operacao: String): Integer;
function Arquivos(DM: TDMFirenet; Req: THorseRequest; const Empresa: String): TJSONObject;
function ArquivoXML(DM: TDMFirenet; Req: THorseRequest; const Empresa: String): TJSONObject;
function ZipNfe(DM: TDMFirenet; Req: THorseRequest; const Empresa: String): TJSONObject;

const
  QuantidadeRelatorios=8;

implementation
uses System.Classes, System.IOUtils, System.Types, System.Zip, Data.DB, FireDAC.Comp.Client, frxClass,
     Main, Funcoes, NfeFast, NfeComum;

const
  PrefixLog='NFE.IMPRESSAO: ';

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

function SemQuebras(const Texto: String): String;
//DeleteLineBreaks do Firenet.
begin
  Result:=Texto.Replace(#13#10,' ').Replace(#13,' ').Replace(#10,' ');
end;

function Emp(DM: TDMFirenet; const Campo: String): String;
begin
  Result:=DM.TBEmpresa.FieldByName(Campo).AsString;
end;

function Par(DM: TDMFirenet; const Campo: String): String;
begin
  Result:=DM.TBParametros.FieldByName(Campo).AsString;
end;

function CriarFormNfeFast(DM: TDMFirenet): TFormNfeFast;
//o NfeFast com todas as queries e transacoes na conexao da requisicao (a do .dfm aponta para o DM de projeto, que pode ser de
//outra empresa).
var i: Integer;
begin
  Result:=TFormNfeFast.Create(nil);
  for i:=0 to Result.ComponentCount-1 do
    if Result.Components[i] is TFDQuery then TFDQuery(Result.Components[i]).Connection:=DM.FDConnection1 else
    if Result.Components[i] is TFDTransaction then TFDTransaction(Result.Components[i]).Connection:=DM.FDConnection1;
end;

function ExportarFast(DM: TDMFirenet; Relatorio: TfrxReport; Form: TFormNfeFast): String;
//ShowReport do Firenet: aqui o PDF em base64, com a logo da empresa no Picture1.
begin
  CarregarLogoSVGFast(DM,Relatorio);
  Result:=ExportarRelatorioBase64(Relatorio,Form.frxPDFExport1);
end;

procedure AbrirNfe(DM: TDMFirenet; NFE_CODIGO: Integer);
begin
  DM.TBNfe.Close;
  DM.TBNfe.ParamByName('codigo').AsInteger:=NFE_CODIGO;
  DM.TBNfe.Open;
  if DM.TBNfe.IsEmpty then
  raise Exception.Create('Nenhuma NFe selecionada.');
end;

function NumeroRelatorio(const Operacao: String): Integer;
//rel01..rel08 -> 1..8; outra op -> 0.
begin
  Result:=StrToIntDef(Copy(Operacao,4,2),0);
  if (Result<1) or (Result>QuantidadeRelatorios) or (Operacao<>Format('rel%.2d',[Result])) then Result:=0;
end;

//###### DANFE #######

function PDFDanfe(DM: TDMFirenet; NFE_CODIGO: Integer): String;
//GerarDANFEFast do FormNfe do Firenet (frxReport1 do NfeFast). Devolve o PDF em base64. Serve tambem para o envio por e-mail e
//WhatsApp (depois).
var
  Form: TFormNfeFast;
  Vencimentos, Valores: array[1..12] of String;
  ValoresFCP, S, Letra: String;
  I: Integer;
begin
  Form:=nil;
  try
    AbrirNfe(DM,NFE_CODIGO);
    DM.AbrirEmpresaParametros;
    Form:=CriarFormNfeFast(DM);

    Form.QY01.Close;
    Form.QY01.ParamByName('codigo').AsInteger:=NFE_CODIGO;
    Form.QY01.Open;
    Form.QY01a.Open;
    Form.QY01a.FetchAll;
    Form.QY01b.Close;
    Form.QY01b.SQL.Text:='select first(12) REE_DTVENCIMENTO, REE_VALOR from RECEBER where REE_NUMDOCTO like :documento '+
                         'order by REE_NUMDOCTO, REE_DTVENCIMENTO';
    Form.QY01b.ParamByName('documento').AsString:='NFE-'+IntToStr(NFE_CODIGO)+'/%';
    Form.QY01b.Open;

    {$REGION 'Alimenta variaveis do relatorio.'}
    Form.frxReport1.Variables['OVERLAY']:=QuotedStr('');
    if Par(DM,'PAR_TIPOAMBIENTE')='2' then
    Form.frxReport1.Variables['OVERLAY']:=QuotedStr('SEM VALOR FISCAL') else
    begin
      if DM.TBNfeNFE_STATUS.Value='A' then Form.frxReport1.Variables['OVERLAY']:=QuotedStr('SEM VALOR FISCAL') else //impressao de espelho.
      if DM.TBNfeNFE_STATUS.Value='I' then Form.frxReport1.Variables['OVERLAY']:=QuotedStr('SEM VALOR FISCAL') else
      if DM.TBNfeNFE_STATUS.Value='C' then Form.frxReport1.Variables['OVERLAY']:=QuotedStr('CANCELADA');
    end;

    //IE ST da empresa no estado do cliente (no Firenet: DM.TBAliquotas.Locate pelo NFE_ESTADO).
    DM.TBAliquotas.Close;
    DM.TBAliquotas.ParamByName('codigo').AsString:=DM.TBNfeNFE_ESTADO.Value;
    DM.TBAliquotas.Open;
    Form.frxReport1.Variables['ALI_IEST']:=QuotedStr(DM.TBAliquotasALI_IEST.Value);

    Form.frxReport1.Variables['TIPOAMBIENTE']:=QuotedStr(Par(DM,'PAR_TIPOAMBIENTE'));
    Form.frxReport1.Variables['EMP_NOME']:=QuotedStr(Emp(DM,'EMP_NOME'));
    Form.frxReport1.Variables['EMP_CNPJ']:=QuotedStr(Emp(DM,'EMP_CNPJ'));
    Form.frxReport1.Variables['EMP_IE']:=QuotedStr(Emp(DM,'EMP_IE'));
    Form.frxReport1.Variables['EMP_IM']:=QuotedStr(Emp(DM,'EMP_IM'));
    Form.frxReport1.Variables['EMP_ENQUADRAMENTO']:=QuotedStr(Emp(DM,'EMP_ENQUADRAMENTO'));
    Form.frxReport1.Variables['ENDERECO']:=QuotedStr(Emp(DM,'EMP_ENDERECO')+',  '+
                                                     Emp(DM,'EMP_NUMERO')+' - '+
                                                     Emp(DM,'EMP_BAIRRO')+' - '+
                                                     Emp(DM,'EMP_CIDADE')+' - '+
                                                     Emp(DM,'EMP_ESTADO')+' - CEP: '+
                                                     Emp(DM,'EMP_CEP')+' - Fone: '+
                                                     Emp(DM,'EMP_FONE1')+' - '+
                                                     Emp(DM,'EMP_HOMEPAGE'));

    if Par(DM,'PAR_TIPOAMBIENTE')='2' then
    Form.frxReport1.Variables['NOMEDESTINATARIO']:=QuotedStr('NF-E EMITIDA EM AMBIENTE DE HOMOLOGACAO - SEM VALOR FISCAL') else
    Form.frxReport1.Variables['NOMEDESTINATARIO']:=QuotedStr(Form.QY01.FieldByName('NFE_NOME').AsString);

    Form.frxReport1.Variables['TOTALPRODUTOS']:=QuotedStr(Format('%m',[Form.QY01NFE_TOTALPRODUTOS.AsExtended+Form.QY01NFE_DESCVALOR.AsExtended]));
    Form.frxReport1.Variables['HORASAIDA']:=QuotedStr(Copy(DM.TBNfeNFE_PROTOCOLODH.Value,12,8));
    Form.frxReport1.Variables['USARCODIGOFAB']:=QuotedStr(Par(DM,'PAR_USARCODIGOFAB'));

    //informacoes adicionais.
    ValoresFCP:='';
    if Form.QY01NFE_TOTALFCP.AsExtended > 0 then ValoresFCP:=ValoresFCP+'Total FCP: '+Format('%m',[Form.QY01NFE_TOTALFCP.AsExtended]);
    if Form.QY01NFE_TOTALFCPST.AsExtended > 0 then ValoresFCP:=ValoresFCP+' Total FCP-ST: '+Format('%m',[Form.QY01NFE_TOTALFCPST.AsExtended]);

    if Form.QY01NFE_TOTALICMSCREDSN.AsExtended>0 then
    S:=SemQuebras(Form.QY01NFE_INFOADICFISCO.Value)+' Permite o aproveitamento do credito de ICMS no valor de '+Format('%m',[Form.QY01NFE_TOTALICMSCREDSN.AsExtended])+' correspondente '+
    'a alíquota de '+Form.QY01NFE_ALIQICMSCREDSN.AsString+'% nos termos do art. 23 da LC 123.'+' - Pedido: '+IntToStr(Form.QY01NFE_VENDA.Value) else
    S:=SemQuebras(Form.QY01NFE_INFOADICFISCO.Value+' - Pedido: '+IntToStr(Form.QY01NFE_VENDA.Value));
    S:=S+' - Tributos aprox: '+Form.QY01NFE_TOTALTRIBUTOSFED.AsString+' Fed. '+Form.QY01NFE_TOTALTRIBUTOSEST.AsString+' Est. e '+Form.QY01NFE_TOTALTRIBUTOSMUN.AsString+' Mun. Fonte: IBPT';
    S:=S+ValoresFCP;
    S:=S+SemQuebras(Form.QY01NFE_INFOCOMPLEMENTAR.Value);

    if Par(DM,'PAR_IMPRIMIRNOMEFANTASIA')='S' then
    begin
      DM.TBClientes.Close;
      DM.TBClientes.ParamByName('codigo').AsInteger:=Form.QY01NFE_CLIENTE.Value;
      DM.TBClientes.Open;
      if DM.TBClientesCLI_TIPOPESSOA.Value='J' then //pessoa fisica nao tem nome fantasia.
      S:=S+' - Nome Fantasia: '+DM.TBClientesCLI_FANTASIA.Value;
    end;
    if Par(DM,'PAR_IMPRIMIRCONDICAO')='S' then
    S:=S+' - Condição pagamento: '+Form.QY01CPG_DESCRICAO.Value;
    if Par(DM,'PAR_IMPRIMIRNUMPEDIDO')='S' then
    S:=S+' - Num. Pedido Cliente: '+Form.QY01NFE_PEDIDOCLIENTE.Value;
    Form.frxReport1.Variables['INFORMACOES']:=QuotedStr(S);

    if Emp(DM,'EMP_ENQUADRAMENTO')='1 - SIMPLES NACIONAL' then
    begin
      Form.frxReport1.Variables['CSOSN-CST']:=QuotedStr('CSOSN');
      //pis e cofins nao aparecem na DANFE.
      if DM.TBNfeNFE_DESTACARIMPOSTOS.Value='S' then
      begin
        Form.frxReport1.Variables['BASEICMS']:=QuotedStr(Format('%m',[Form.QY01NFE_BASEICMS.AsExtended]));
        Form.frxReport1.Variables['TOTALICMS']:=QuotedStr(Format('%m',[Form.QY01NFE_TOTALICMS.AsExtended]));
        Form.frxReport1.Variables['TOTALIPI']:=QuotedStr(Format('%m',[Form.QY01NFE_TOTALIPI.AsExtended]));
      end else
      begin
        Form.frxReport1.Variables['BASEICMS']:=QuotedStr(Format('%m',[0.00]));
        Form.frxReport1.Variables['TOTALICMS']:=QuotedStr(Format('%m',[0.00]));
        Form.frxReport1.Variables['TOTALIPI']:=QuotedStr(Format('%m',[0.00]));
      end;
    end else
    begin //demais empresas.
      Form.frxReport1.Variables['CSOSN-CST']:=QuotedStr('CST');
      Form.frxReport1.Variables['BASEICMS']:=QuotedStr(Format('%m',[Form.QY01NFE_BASEICMS.AsExtended]));
      Form.frxReport1.Variables['TOTALICMS']:=QuotedStr(Format('%m',[Form.QY01NFE_TOTALICMS.AsExtended]));
      Form.frxReport1.Variables['TOTALIPI']:=QuotedStr(Format('%m',[Form.QY01NFE_TOTALIPI.AsExtended]));
    end;
    {$ENDREGION}

    {$REGION 'Contas a receber (ate 12 parcelas).'}
    for I:=1 to 12 do
    begin
      Vencimentos[I]:='';
      Valores[I]:='';
    end;
    I:=0;
    while (not Form.QY01b.Eof) and (I<12) do
    begin
      Inc(I);
      Vencimentos[I]:=FormatDateTime('dd"/"mm"/"yyyy',Form.QY01bREE_DTVENCIMENTO.Value);
      Valores[I]:=Format('%m',[Form.QY01bREE_VALOR.AsExtended]);
      Form.QY01b.Next;
    end;
    for I:=1 to 12 do
    begin
      Letra:=Chr(Ord('A')+I-1);
      Form.frxReport1.Variables['VECTO_'+Letra]:=QuotedStr(Vencimentos[I]);
      Form.frxReport1.Variables['VALOR_'+Letra]:=QuotedStr(Valores[I]);
    end;
    {$ENDREGION}

    Result:=ExportarFast(DM,Form.frxReport1,Form);
  finally
    FreeAndNil(Form);
  end;
end;

function Danfe(DM: TDMFirenet; Req: THorseRequest): TJSONObject;
//op danfe: NFE_CODIGO. DANFE (e "Salvar PDF DANFE como...") do FormNfe: o PDF em base64.
var NFE_CODIGO: Integer;
begin
  try
    NFE_CODIGO:=SoNumeros(Req.ContentFields.Field('NFE_CODIGO').AsString);
    FormMain.Logar(PrefixLog+'(danfe) '+NFE_CODIGO.ToString+' por '+ApelidoUsuario(Req));
    Result:=RetornoOK(TJSONString.Create(PDFDanfe(DM,NFE_CODIGO)));
  except on ex:Exception do
    begin
      FormMain.Logar(PrefixLog+'(danfe) exception: '+ex.Message);
      Result:=RetornoErro(ex.Message);
    end;
  end;
end;

//###### RELATORIOS #######

function Relatorio(DM: TDMFirenet; Req: THorseRequest; Numero: Integer): TJSONObject;
//rel01..rel08: BitBtn1Click do NfeRel do Firenet (Numero = ComboBox1.ItemIndex + 1).
//Filtros: DATAINICIAL e DATAFINAL (aaaa-mm-dd), STATUS (TODAS, ABERTAS, FINALIZADAS, CANCELADAS ou INUTILIZADAS), VENDEDOR/VEN_NOME,
//CLIENTE/CLI_NOME e CFOP/NAT_DESCRICAO (os nomes so vao para o cabecalho). No Firenet os filtros vinham concatenados no SQL; aqui
//vao como parametros.
var
  Form: TFormNfeFast;
  Query: TFDQuery;
  Report: TfrxReport;
  Where, Status, Titulo, Apelido, PDF: String;
  DataInicial, DataFinal: TDateTime;
  Vendedor, Cliente, CFOP: Integer;

  function IfThen(Condicao: Boolean; const Sim, Nao: String): String;
  begin
    if Condicao then Result:=Sim else Result:=Nao;
  end;

  function Campo(const Nome: String): String;
  begin
    Result:=Copy(Trim(Req.ContentFields.Field(Nome).AsString),1,100);
  end;

  function Data(const Nome: String): TDateTime;
  //aaaa-mm-dd (PettFieldDate).
  var Texto: String;
  begin
    Texto:=Copy(Campo(Nome),1,10);
    if (Length(Texto)<>10) or not TryEncodeDate(StrToIntDef(Copy(Texto,1,4),0),StrToIntDef(Copy(Texto,6,2),0),
                                                StrToIntDef(Copy(Texto,9,2),0),Result) then
    raise Exception.Create('Informe o período do relatório.');
  end;

  procedure Cabecalho(R: TfrxReport; const T: String);
  //variaveis comuns dos relatorios do NfeRel.
  begin
    R.Variables['TITULO']:=QuotedStr(T);
    R.Variables['USUARIO']:=QuotedStr(Apelido);
    R.Variables['HEADER1']:=QuotedStr(Emp(DM,'EMP_NOME'));
    R.Variables['HEADER2']:=QuotedStr(Emp(DM,'EMP_FONE1')+' - '+Emp(DM,'EMP_EMAIL'));
    R.Variables['HEADER3']:=QuotedStr(Emp(DM,'EMP_CNPJ'));
    R.Variables['DATAINICIAL']:=QuotedStr(FormatDateTime('dd"/"mm"/"yyyy',DataInicial));
    R.Variables['DATAFINAL']:=QuotedStr(FormatDateTime('dd"/"mm"/"yyyy',DataFinal));
  end;

  procedure Filtros(R: TfrxReport);
  begin
    R.Variables['STATUS']:=QuotedStr(Status);
    R.Variables['CLI_CODIGO']:=QuotedStr(IfThen(Cliente>0,IntToStr(Cliente),''));
    R.Variables['CLI_NOME']:=QuotedStr(Campo('CLI_NOME'));
    R.Variables['VEN_CODIGO']:=QuotedStr(IfThen(Vendedor>0,IntToStr(Vendedor),''));
    R.Variables['VEN_NOME']:=QuotedStr(Campo('VEN_NOME'));
    R.Variables['NAT_CODIGO']:=QuotedStr(IfThen(CFOP>0,IntToStr(CFOP),''));
    R.Variables['NAT_DESCRICAO']:=QuotedStr(Campo('NAT_DESCRICAO'));
  end;

  procedure AplicarFiltros(Q: TFDQuery);
  begin
    Q.ParamByName('datainicial').AsDate:=DataInicial;
    Q.ParamByName('datafinal').AsDate:=DataFinal;
    if Vendedor>0 then Q.ParamByName('vendedor').AsInteger:=Vendedor;
    if Cliente>0 then Q.ParamByName('cliente').AsInteger:=Cliente;
    if CFOP>0 then Q.ParamByName('cfop').AsInteger:=CFOP;
  end;

begin
  Form:=nil;
  try
    try
      if (Numero<1) or (Numero>QuantidadeRelatorios) then
      raise Exception.Create('Relatório inválido.');

      Apelido:=ApelidoUsuario(Req);
      DataInicial:=Data('DATAINICIAL');
      DataFinal:=Data('DATAFINAL');
      Status:=UpperCase(Campo('STATUS'));
      if Status='' then Status:='TODAS';
      Vendedor:=SoNumeros(Campo('VENDEDOR'));
      Cliente:=SoNumeros(Campo('CLIENTE'));
      CFOP:=SoNumeros(Campo('CFOP'));
      FormMain.Logar(PrefixLog+'(rel'+Format('%.2d',[Numero])+') por '+Apelido);

      Where:='';
      if Status='ABERTAS' then Where:=' and NFE_STATUS=''A''' else
      if Status='FINALIZADAS' then Where:=' and NFE_STATUS=''F''' else
      if Status='CANCELADAS' then Where:=' and NFE_STATUS=''C''' else
      if Status='INUTILIZADAS' then Where:=' and NFE_STATUS=''I''';
      if Vendedor>0 then Where:=Where+' and NFE_VENDEDOR=:vendedor';
      if Cliente>0 then Where:=Where+' and NFE_CLIENTE=:cliente';
      if CFOP>0 then
      begin
        //no relatorio por CFOP dos itens o filtro e a CFOP do item.
        if Numero=5 then Where:=Where+' and NFI_CFOP=:cfop' else Where:=Where+' and NFE_CFOP=:cfop';
      end;

      DM.AbrirEmpresaParametros;
      Form:=CriarFormNfeFast(DM);
      Query:=nil;
      Report:=nil;

      case Numero of
        1: begin
             {$REGION 'NFe por status'}
             Query:=Form.QY02;
             Report:=Form.frxReport2;
             Titulo:='NFe por status';
             Query.Close;
             Query.SQL.Text:=
               'select NFE_CODIGO, NFE_CLIENTE, NFE_DTEMISSAO, NFE_VALORTOTAL, NFE_CHAVEACESSO, CLI_NOME, '+
               'case NFE_STATUS '+
               '  when ''A'' then ''ABERTA'''+
               '  when ''F'' then ''FINALIZADA'''+
               '  when ''C'' then ''CANCELADA'''+
               '  when ''I'' then ''INUTILIZADA'''+
               'end as NFE_STATUS from NFE '+
               'left join CLIENTES on NFE_CLIENTE=CLI_CODIGO '+
               'where NFE_DTEMISSAO between :datainicial and :datafinal '+Where+' '+
               'order by NFE_STATUS, NFE_DTEMISSAO, NFE_CODIGO desc';
             {$ENDREGION}
           end;
        2: begin
             {$REGION 'NFe ordenado por codigo'}
             Query:=Form.QY03;
             Report:=Form.frxReport3;
             Titulo:='NFe ordenado por código';
             Query.Close;
             Query.SQL.Text:=
               'select NFE_CODIGO, NFE_CLIENTE, NFE_DTEMISSAO, NFE_VALORTOTAL, '+
               'NFE_CHAVEACESSO, CLI_NOME, NFE_STATUS from NFE '+
               'left join CLIENTES on NFE_CLIENTE=CLI_CODIGO '+
               'where NFE_DTEMISSAO between :datainicial and :datafinal '+Where+' '+
               'order by NFE_CODIGO desc';
             {$ENDREGION}
           end;
        3: begin
             {$REGION 'NFe com itens'}
             Query:=Form.QY04;
             Report:=Form.frxReport4;
             Titulo:='NFe com itens';
             Query.Close;
             Query.SQL.Text:=
               'select NFE_CODIGO, NFE_CLIENTE, NFE_DTEMISSAO, NFE_NOME, NFE_TOTALCOFINS, NFE_TOTALICMS, '+
               'NFE_TOTALICMSST, NFE_TOTALIPI, NFE_TOTALPIS, NFE_VALORTOTAL from NFE '+
               'where NFE_DTEMISSAO between :datainicial and :datafinal '+Where+' '+
               'order by NFE_STATUS, NFE_DTEMISSAO, NFE_CODIGO desc';
             {$ENDREGION}
           end;
        4: begin
             {$REGION 'NFe por CFOP'}
             Query:=Form.QY05;
             Report:=Form.frxReport5;
             Titulo:='NFe por CFOP';
             Query.Close;
             Query.SQL.Text:=
               'select NFE_CODIGO, NFE_CLIENTE, NFE_DESCVALOR, NFE_DTEMISSAO, NFE_VALORTOTAL, NFE_CHAVEACESSO, '+
               'NFE_STATUS, NFE_CFOP, NFE_CFOPDESC, NFE_NOME, NFE_CONDICAO, NFE_TOTALITENS, CLI_NOME, CPG_DESCRICAO from NFE '+
               'left join CLIENTES on NFE_CLIENTE=CLI_CODIGO '+
               'left join CONDICOES on NFE_CONDICAO=CPG_CODIGO '+
               'where NFE_DTEMISSAO between :datainicial and :datafinal '+Where+' '+
               'order by NFE_CFOP, CLI_NOME, NFE_DTEMISSAO desc';
             {$ENDREGION}
           end;
        5: begin
             {$REGION 'NFe por CFOP dos Itens'}
             Query:=Form.QY09;
             Report:=Form.frxReport9;
             Titulo:='NFe por CFOP dos Itens';
             Query.Close;
             Query.SQL.Text:=
               'select NFI_CFOP, NFI_DESCRICAO, NFI_DESCVALOR, NFI_QUANTIDADE, NFI_PRODUTO, NFI_VALORTOTAL, CLI_NOME, '+
               'NAT_DESCRICAO, NFE_CODIGO, NFE_CLIENTE, NFE_DTEMISSAO, NFE_STATUS, NFE_NOME from NFEITENS '+
               'left join NATUREZAS on NFI_CFOP=NAT_CODIGO '+
               'left join NFE on NFI_NOTA=NFE_CODIGO '+
               'left join CLIENTES on NFE_CLIENTE=CLI_CODIGO '+
               'where NFE_DTEMISSAO between :datainicial and :datafinal '+Where+' '+
               'order by NFI_CFOP, CLI_NOME, NFI_PRODUTO, NFE_DTEMISSAO desc';
             {$ENDREGION}
           end;
        6: begin
             {$REGION 'Recibos de NFe'}
             Query:=Form.QY06;
             Report:=Form.frxReport6;
             Titulo:='Entrega de tickets de recibo da NFe';
             Query.Close;
             Query.SQL.Text:=
               'select NFE_CODIGO, NFE_CLIENTE, NFE_NOME, NFE_DTEMISSAO, NFE_VALORTOTAL, NFE_VENDEDOR, VEN_NOME from NFE '+
               'left join VENDEDORES on NFE_VENDEDOR=VEN_CODIGO '+
               'where NFE_DTEMISSAO between :datainicial and :datafinal '+Where+' order by VEN_NOME, NFE_NOME, NFE_CODIGO desc';
             {$ENDREGION}
           end;
      end;

      if Numero<=6 then
      begin
        AplicarFiltros(Query);
        Query.Open;
        if Numero=3 then Form.QY04a.Open; //itens de cada nota (master/detail pelo DS04).
        Cabecalho(Report,Titulo);
        Filtros(Report);
      end else
      if Numero=7 then
      begin
        {$REGION 'Verificacao de numeracao'}
        //numeros que faltam entre as NFe (fora as faixas inutilizadas). Nao usa os filtros, como no Firenet.
        Report:=Form.frxReport7;
        Form.QY07.Close;
        Form.QY07.Open;
        Form.CriarTabela;
        Cabecalho(Report,'Verificação de numeração de NFe que faltam.');
        {$ENDREGION}
      end else
      begin
        {$REGION 'Inutilizacoes no periodo'}
        Report:=Form.frxReport8;
        Form.QY08.Close;
        Form.QY08.ParamByName('datainicial').AsDate:=DataInicial;
        Form.QY08.ParamByName('datafinal').AsDate:=DataFinal;
        Form.QY08.Open;
        Cabecalho(Report,'Inutilizações no período.');
        {$ENDREGION}
      end;

      PDF:=ExportarFast(DM,Report,Form);
      Result:=RetornoOK(TJSONString.Create(PDF));

    except on ex:Exception do
      begin
        FormMain.Logar(PrefixLog+'(relatorio '+Numero.ToString+') exception: '+ex.Message);
        Result:=RetornoErro(ex.Message);
      end;
    end;
  finally
    FreeAndNil(Form);
  end;
end;

//###### ARQUIVOS XML #######

function NomeSeguro(const Nome: String): Boolean;
//so o nome do arquivo, sem pasta (evita sair da pasta das NFe).
begin
  Result:=(Nome<>'') and (Nome=ExtractFileName(Nome)) and (Pos('..',Nome)=0) and (Pos(':',Nome)=0);
end;

function ArquivosDaNfe(const Pasta, Chave: String; const Tipos: array of String): TStringDynArray;
//arquivos <chave>-<tipo>.* da pasta (procNFe, procCCe, procCancNFe, procInutNFe).
var
  Lista: TStringList;
  Arqs: TStringDynArray;
  Tipo, Arq: String;
begin
  Lista:=TStringList.Create;
  try
    if TDirectory.Exists(Pasta) then
    for Tipo in Tipos do
    begin
      Arqs:=TDirectory.GetFiles(Pasta,Chave+Tipo);
      for Arq in Arqs do Lista.Add(Arq);
    end;
    Result:=Lista.ToStringArray;
  finally
    Lista.Free;
  end;
end;

function ZipBase64(const Arqs: TStringDynArray): String;
//ZIP em memoria com os arquivos (so o nome, sem a pasta) em base64.
var
  Stream: TMemoryStream;
  Zip: TZipFile;
  Arq: String;
begin
  Stream:=TMemoryStream.Create;
  try
    Zip:=TZipFile.Create;
    try
      Zip.Open(Stream,zmWrite);
      for Arq in Arqs do
      Zip.Add(Arq,ExtractFileName(Arq));
      Zip.Close;
    finally
      Zip.Free;
    end;
    Result:=StreamToBase64(Stream);
  finally
    Stream.Free;
  end;
end;

function Arquivos(DM: TDMFirenet; Req: THorseRequest; const Empresa: String): TJSONObject;
//op arquivos: NFE_CODIGO. Lista os XMLs da NFe (<chave>*.xml na pasta do mes da emissao), como o ArquivosXMLDaNFe1Click do Firenet.
//Devolve [{NOME, TAMANHO, DATA}] (pode vir vazio).
var
  Lista: TJSONArray;
  Item: TJSONObject;
  Pasta, Arq: String;
begin
  Lista:=nil;
  try
    AbrirNfe(DM,SoNumeros(Req.ContentFields.Field('NFE_CODIGO').AsString));
    if Trim(DM.TBNfeNFE_CHAVEACESSO.Value)='' then
    raise Exception.Create('Esta NFe não tem chave de acesso.');
    Pasta:=PastaNfe(Empresa,DM.TBNfeNFE_DTEMISSAO.Value);
    Lista:=TJSONArray.Create;
    if TDirectory.Exists(Pasta) then
    for Arq in TDirectory.GetFiles(Pasta,Trim(DM.TBNfeNFE_CHAVEACESSO.Value)+'*.xml') do
    begin
      Item:=TJSONObject.Create;
      Item.AddPair('NOME',ExtractFileName(Arq));
      Item.AddPair('TAMANHO',TJSONNumber.Create(TFile.GetSize(Arq)));
      Item.AddPair('DATA',FormatDateTime('yyyy"-"mm"-"dd"T"hh":"nn":"ss',TFile.GetLastWriteTime(Arq)));
      Lista.AddElement(Item);
    end;
    Result:=RetornoOK(Lista);
    Lista:=nil;
  except on ex:Exception do
    begin
      FreeAndNil(Lista);
      FormMain.Logar(PrefixLog+'(arquivos) exception: '+ex.Message);
      Result:=RetornoErro(ex.Message);
    end;
  end;
end;

function ArquivoXML(DM: TDMFirenet; Req: THorseRequest; const Empresa: String): TJSONObject;
//op xml: NFE_CODIGO e NOME (um dos arquivos da op arquivos). Devolve {NOME, ARQUIVO (base64)}.
var
  Retorno: TJSONObject;
  Nome, Chave, Arq: String;
begin
  try
    AbrirNfe(DM,SoNumeros(Req.ContentFields.Field('NFE_CODIGO').AsString));
    Chave:=Trim(DM.TBNfeNFE_CHAVEACESSO.Value);
    Nome:=Trim(Req.ContentFields.Field('NOME').AsString);
    if (Chave='') or not NomeSeguro(Nome) or not Nome.StartsWith(Chave) or not SameText(ExtractFileExt(Nome),'.xml') then
    raise Exception.Create('Arquivo inválido.');
    Arq:=PastaNfe(Empresa,DM.TBNfeNFE_DTEMISSAO.Value)+Nome;
    if not TFile.Exists(Arq) then
    raise Exception.Create('Arquivo não encontrado: '+Nome);
    Retorno:=TJSONObject.Create;
    Retorno.AddPair('NOME',Nome);
    Retorno.AddPair('ARQUIVO',FileToBase64(Arq));
    Result:=RetornoOK(Retorno);
  except on ex:Exception do
    begin
      FormMain.Logar(PrefixLog+'(xml) exception: '+ex.Message);
      Result:=RetornoErro(ex.Message);
    end;
  end;
end;

function ZipNfe(DM: TDMFirenet; Req: THorseRequest; const Empresa: String): TJSONObject;
//op zip: NFE_CODIGO. "Salvar ZIP XMLs como..." do FormNfe: procNFe, procCCe, procCancNFe e procInutNFe da nota.
//Devolve {NOME (<chave>.zip), ARQUIVO (base64)}.
var
  Retorno: TJSONObject;
  Chave: String;
  Arqs: TStringDynArray;
begin
  try
    AbrirNfe(DM,SoNumeros(Req.ContentFields.Field('NFE_CODIGO').AsString));
    if DM.TBNfeNFE_STATUS.Value='A' then
    raise Exception.Create('NFe não finalizada, cancelada ou inutilizada.');
    Chave:=Trim(DM.TBNfeNFE_CHAVEACESSO.Value);
    if Chave='' then
    raise Exception.Create('Esta NFe não tem chave de acesso.');
    Arqs:=ArquivosDaNfe(PastaNfe(Empresa,DM.TBNfeNFE_DTEMISSAO.Value),Chave,
                        ['-procNFe.*','-procCCe.*','-procCancNFe.*','-procInutNFe.*']);
    if Length(Arqs)=0 then
    raise Exception.Create('Nenhum arquivo XML desta NFe foi encontrado no servidor.');
    Retorno:=TJSONObject.Create;
    Retorno.AddPair('NOME',Chave+'.zip');
    Retorno.AddPair('ARQUIVO',ZipBase64(Arqs));
    Result:=RetornoOK(Retorno);
  except on ex:Exception do
    begin
      FormMain.Logar(PrefixLog+'(zip) exception: '+ex.Message);
      Result:=RetornoErro(ex.Message);
    end;
  end;
end;

end.
