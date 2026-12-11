//Atualizacoes:
//2026.12.02 - Criada: impressao e relatorios do FormVendas do Firenet para o Angus (rota firenet/vendas).
//             Imprimir (menu Imprimir): pedido de vendas, orcamento, pedido A5, pedido com ordem de producao, ordem de
//             separacao e etiqueta para embalagem modelo 2 (VendasFast). Relatorios (rel01..rel31): os 31 relatorios do
//             VendasRel, com o codigo do BitBtn1Click do Firenet copiado (os campos da tela viram registros com o mesmo nome).
//2026.12.02 - PDFVenda separado do Imprimir, para o envio do pedido/orcamento por WhatsApp.
//2026.12.04 - Vendas por familia, grupo e marca (rel21..rel23): filtros ComboBox8 (entrada/saida) e ComboBox9 (devolucao, NAT_DEVOLUCAO
//             pelo left join NATUREZAS), como no VendasRel do Firenet.
unit VendasImpressao;

//##############################################################################
// Os relatorios rel01..rel31 sao o BitBtn1Click do VendasRel do Firenet quase //
// literal: o Angus manda os filtros com o nome dos campos do form (Edit1,    //
// ComboBox4, MaskEdit1...) e eles viram registros TCampoRel (Text e          //
// ItemIndex), entao o SQL e as variaveis do relatorio sao os mesmos.         //
// Trocas: Application.CreateForm -> CriarFormVendasFast (conexao da          //
// requisicao), ShowReport -> ExportarFast (PDF base64 com a logo),           //
// DM.UsuarioLogin -> Apelido. Os campos do Angus (VendasRel.jsx):            //
//   Edit1/2 vendedor, Edit3/4 cliente, Edit5/6 grupo, Edit7 qtde, Edit8/9    //
//   produto, Edit10/27 lote, Edit11/12 marca, Edit13/14 condicao, Edit15/16  //
//   familia, Edit17/18 cidade, Edit19/20 estado, Edit21/22 ramo de           //
//   atividade, Edit23/24 local de trabalho, Edit25/26 fornecedor             //
//   (transportadora), Edit28/29/30 classificacao fiscal, Edit31/32           //
//   representante, MaskEdit1/2 datas (dd/mm/aaaa), ComboBox2 frete, 3 tabela //
//   de preco (ComboBox3_IDX = ItemIndex), 4 status, 5 tipo de data, 6 via    //
//   internet, 7 entregue, 8 entrada/saida, 9 devolucao.                      //
//##############################################################################

interface

uses System.SysUtils, System.JSON, Horse, DataModFirenet, VendasFast, frxClass;

function Imprimir(DM: TDMFirenet; Req: THorseRequest): TJSONObject;
function PDFVenda(DM: TDMFirenet; VED_CODIGO: Integer; Tipo: String; const Apelido: String): String;
function Relatorio(DM: TDMFirenet; Req: THorseRequest; Numero: Integer): TJSONObject;
function NumeroRelatorio(const Operacao: String): Integer;

function CriarFormVendasFast(DM: TDMFirenet): TFormVendasFast;
function ExportarFast(DM: TDMFirenet; Relatorio: TfrxReport; Form: TFormVendasFast): String;

implementation
uses System.Classes, Main, Funcoes, FireDAC.Comp.Client;

type
  TCampoRel = record
    Text: String;
    ItemIndex: Integer;
  end;

const
  PrefixLog='VENDAS.IMPRESSAO: ';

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

function NumeroRelatorio(const Operacao: String): Integer;
//rel01..rel31 exatos (cada um e uma funcao no controle de acessos); outra op = 0.
begin
  Result:=StrToIntDef(Copy(Operacao,4,2),0);
  if (Result<1) or (Result>31) or (Operacao<>Format('rel%.2d',[Result])) then Result:=0;
end;

procedure AbrirEmpresaParametros(DM: TDMFirenet);
begin
  DM.TBEmpresa.Close;
  DM.TBEmpresa.ParamByName('codigo').AsInteger:=1;
  DM.TBEmpresa.Open;
  DM.TBParametros.Close;
  DM.TBParametros.ParamByName('codigo').AsInteger:=1;
  DM.TBParametros.Open;
end;

function CriarFormVendasFast(DM: TDMFirenet): TFormVendasFast;
//o VendasFast com todas as queries e transacoes na conexao da requisicao (a do .dfm aponta para o DM de projeto,
//que pode ser de outra empresa).
var i: Integer;
begin
  Result:=TFormVendasFast.Create(nil);
  for i:=0 to Result.ComponentCount-1 do
    if Result.Components[i] is TFDQuery then TFDQuery(Result.Components[i]).Connection:=DM.FDConnection1 else
    if Result.Components[i] is TFDTransaction then TFDTransaction(Result.Components[i]).Connection:=DM.FDConnection1;
end;

function ExportarFast(DM: TDMFirenet; Relatorio: TfrxReport; Form: TFormVendasFast): String;
//ShowReport do Firenet: aqui o PDF em base64. A logo vai no Picture1 (e no Picture2 do relatorio que usa).
begin
  CarregarLogoSVGFast(DM,Relatorio);
  CarregarLogoSVGFast(DM,Relatorio,'Picture2');
  Result:=ExportarRelatorioBase64(Relatorio,Form.frxPDFExport1);
end;

function PDFVenda(DM: TDMFirenet; VED_CODIGO: Integer; Tipo: String; const Apelido: String): String;
//menu Imprimir do FormVendas. VED_CODIGO e TIPO: PEDIDO (Pedido de Vendas), ORCAMENTO (Pedido de Vendas como Orcamento),
//A5 (Pedido de Vendas A5), PRODUCAO (Pedido de Vendas com Ordem de Producao), SEPARACAO (Ordem de Separacao) e
//ETIQUETA (Etiqueta para embalagem modelo 2).
//Devolve o PDF em base64. Usado pelo Imprimir e pelo envio por WhatsApp (Firenet.WhatsApp).
var
  FormVendasFast: TFormVendasFast;
  I: Integer;
  Titulo, PDF: String;
begin
  FormVendasFast:=nil;
  try
    Tipo:=UpperCase(Tipo);
    PDF:='';
    DM.TBVendas.Close;
    DM.TBVendas.ParamByName('codigo').AsInteger:=VED_CODIGO;
    DM.TBVendas.Open;
    if DM.TBVendas.IsEmpty then
    raise Exception.Create('Nenhum pedido de venda selecionado.');
    AbrirEmpresaParametros(DM);

    FormVendasFast:=CriarFormVendasFast(DM);

    if (Tipo='PEDIDO') or (Tipo='ORCAMENTO') then
    begin
      {$REGION 'ImprimirPedidoDeVendaFast do FormVendas'}
      if Tipo='ORCAMENTO' then
      begin
        if DM.TBVendasVED_STATUS.Value<>'A' then
        raise Exception.Create('Somente pedidos em aberto podem ser impresso como orçamento.');
        Titulo:='Orçamento';
      end else
      Titulo:='Pedido de Venda';

      FormVendasFast.QY30.Close;
      FormVendasFast.QY30a.Close;
      FormVendasFast.QY30b.Close;
      FormVendasFast.QY30c.Close;

      FormVendasFast.QY30.ParamByName('codigo').AsInteger:=DM.TBVendasVED_CODIGO.Value;
      FormVendasFast.QY30a.ParamByName('codigo').AsInteger:=DM.TBVendasVED_CODIGO.Value;

      FormVendasFast.QY30b.SQL.Clear;
      if not DM.TBVendasVED_NOTA.IsNull then
      FormVendasFast.QY30b.SQL.Add(
        'select REE_NUMDOCTO, REE_DESCRICAO, REE_DTEMISSAO, REE_DTVENCIMENTO, REE_VALOR, '+
        'case when REE_STATUS=''A'' then ''ABERTO'' when REE_STATUS=''B'' then ''BAIXADO'' when REE_STATUS=''C'' then ''CANCELADO'' else ''---'' end as STATUS from RECEBER '+
        'where REE_CLIENTE='+QuotedStr(IntToStr(DM.TBVendasVED_CLIENTE.Value))+' '+
        'and REE_NUMDOCTO like '+QuotedStr('NF-'+IntToStr(DM.TBVendasVED_NOTA.Value)+'/%')+' order by REE_DTVENCIMENTO') else
      if not DM.TBVendasVED_NFE.IsNull then
      FormVendasFast.QY30b.SQL.Add(
        'select REE_NUMDOCTO, REE_DESCRICAO, REE_DTEMISSAO, REE_DTVENCIMENTO, REE_VALOR, '+
        'case when REE_STATUS=''A'' then ''ABERTO'' when REE_STATUS=''B'' then ''BAIXADO'' when REE_STATUS=''C'' then ''CANCELADO'' else ''---'' end as STATUS from RECEBER '+
        'where REE_CLIENTE='+QuotedStr(IntToStr(DM.TBVendasVED_CLIENTE.Value))+' '+
        'and REE_NUMDOCTO like '+QuotedStr('NFE-'+IntToStr(DM.TBVendasVED_NFE.Value)+'/%')+' order by REE_DTVENCIMENTO') else
      FormVendasFast.QY30b.SQL.Add(
        'select REE_NUMDOCTO, REE_DESCRICAO, REE_DTEMISSAO, REE_DTVENCIMENTO, REE_VALOR, '+
        'case when REE_STATUS=''A'' then ''ABERTO'' when REE_STATUS=''B'' then ''BAIXADO'' when REE_STATUS=''C'' then ''CANCELADO'' else ''---'' end as STATUS from RECEBER '+
        'where REE_CLIENTE='+QuotedStr(IntToStr(DM.TBVendasVED_CLIENTE.Value))+' '+
        'and REE_NUMDOCTO like '+QuotedStr(IntToStr(DM.TBVendasVED_CODIGO.Value)+'/%')+' order by REE_DTVENCIMENTO');

      if DM.TBVendasVED_STATUS.Value='A' then
      FormVendasFast.QY30c.ParamByName('codigo').AsInteger:=DM.TBVendasVED_CODIGO.Value else
      FormVendasFast.QY30c.ParamByName('codigo').AsInteger:=0; //abre dataset sem dados.

      FormVendasFast.QY30.Open;
      FormVendasFast.QY30a.Open;
      FormVendasFast.QY30b.Open;
      FormVendasFast.QY30c.Open;

      FormVendasFast.frxReport30.Variables['TITULO']:=QuotedStr(Titulo);
      FormVendasFast.frxReport30.Variables['USUARIO']:=QuotedStr(Apelido);
      FormVendasFast.frxReport30.Variables['HEADER1']:=QuotedStr(DM.TBEmpresaEMP_NOME.Value);
      FormVendasFast.frxReport30.Variables['HEADER2']:=QuotedStr(DM.TBEmpresaEMP_ENDERECO.Value+', '+DM.TBEmpresaEMP_NUMERO.Value+' - '+DM.TBEmpresaEMP_BAIRRO.Value);
      FormVendasFast.frxReport30.Variables['HEADER3']:=QuotedStr(DM.TBEmpresaEMP_CIDADE.Value+'/'+DM.TBEmpresaEMP_ESTADO.Value+' - '+DM.TBEmpresaEMP_CEP.Value);
      FormVendasFast.frxReport30.Variables['HEADER4']:=QuotedStr(DM.TBEmpresaEMP_CNPJ.Value+' - '+DM.TBEmpresaEMP_FONE1.Value+' - '+DM.TBEmpresaEMP_EMAIL.Value);
      FormVendasFast.frxReport30.Variables['EMP_NOME']:=QuotedStr(DM.TBEmpresaEMP_NOME.Value);
      FormVendasFast.frxReport30.Variables['EMP_ENQUADRAMENTO']:=QuotedStr(DM.TBEmpresaEMP_ENQUADRAMENTO.Value);
      FormVendasFast.frxReport30.Variables['OVERLAY']:=QuotedStr('');
      if DM.TBVendasVED_STATUS.Value='I' then FormVendasFast.frxReport30.Variables['OVERLAY']:=QuotedStr('INUTILIZADO') else
      if DM.TBVendasVED_STATUS.Value='C' then FormVendasFast.frxReport30.Variables['OVERLAY']:=QuotedStr('CANCELADO');
      FormVendasFast.frxReport30.Variables['SALDOACUMULADO']:=QuotedStr('AAA');

      if (DM.TBParametrosPAR_IMPRIMIRSALDOAC.Value='S') and (DM.TBVendasVED_STATUS.Value<>'F') then
      begin
        DM.Query1.Close;
        DM.Query1.SQL.Clear;
        DM.Query1.SQL.Add('select sum(REE_VALOR) as VALOR from RECEBER where REE_CLIENTE=:codigo and REE_STATUS=''A'' ');
        DM.Query1.ParamByName('codigo').AsInteger:=DM.TBVendasVED_CLIENTE.Value;
        DM.Query1.Open;
        FormVendasFast.frxReport30.Variables['SALDOACUMULADO']:=QuotedStr('- SALDO DEVEDOR ACUMULADO: '+FormatFloat('"R$ "#,##0.00',DM.Query1.FieldByName('VALOR').AsExtended));
        DM.Query1.Close;
      end;
      FormVendasFast.frxReport30.Variables['CANHOTO']:=QuotedStr('SIM');
      PDF:=ExportarFast(DM,FormVendasFast.frxReport30,FormVendasFast);
      {$ENDREGION}
    end else

    if Tipo='A5' then
    begin
      {$REGION 'PedidoDeVendasA51Click'}
      FormVendasFast.QY31.Close;
      FormVendasFast.QY31a.Close;
      FormVendasFast.QY31.ParamByName('codigo').AsInteger:=DM.TBVendasVED_CODIGO.Value;
      FormVendasFast.QY31a.ParamByName('codigo').AsInteger:=DM.TBVendasVED_CODIGO.Value;
      FormVendasFast.QY31.Open;
      FormVendasFast.QY31a.Open;
      FormVendasFast.frxReport31.Variables['TITULO']:=QuotedStr('Pedido de Vendas');
      FormVendasFast.frxReport31.Variables['USUARIO']:=QuotedStr(Apelido);
      FormVendasFast.frxReport31.Variables['HEADER1']:=QuotedStr(DM.TBEmpresaEMP_NOME.Value);
      FormVendasFast.frxReport31.Variables['HEADER2']:=QuotedStr(DM.TBEmpresaEMP_EMAIL.Value);
      FormVendasFast.frxReport31.Variables['HEADER3']:=QuotedStr(DM.TBEmpresaEMP_CNPJ.Value);
      FormVendasFast.frxReport31.Variables['HEADER4']:=QuotedStr(DM.TBEmpresaEMP_FONE1.Value);
      FormVendasFast.frxReport31.Variables['EMP_NOME']:=QuotedStr(DM.TBEmpresaEMP_NOME.Value);
      FormVendasFast.frxReport31.Variables['EMP_ENQUADRAMENTO']:=QuotedStr(DM.TBEmpresaEMP_ENQUADRAMENTO.Value);
      FormVendasFast.frxReport31.Variables['OVERLAY']:=QuotedStr('');
      if DM.TBVendasVED_STATUS.Value='I' then FormVendasFast.frxReport31.Variables['OVERLAY']:=QuotedStr('INUTILIZADO') else
      if DM.TBVendasVED_STATUS.Value='C' then FormVendasFast.frxReport31.Variables['OVERLAY']:=QuotedStr('CANCELADO');
      if DM.TBEmpresaEMP_ENQUADRAMENTO.Value='1 - SIMPLES NACIONAL' then
      FormVendasFast.frxReport31.Variables['CSOSN-CST']:=QuotedStr('CSOSN') else
      FormVendasFast.frxReport31.Variables['CSOSN-CST']:=QuotedStr('CST');
      FormVendasFast.frxReport31.Variables['SALDOACUMULADO']:=QuotedStr('');
      PDF:=ExportarFast(DM,FormVendasFast.frxReport31,FormVendasFast);
      {$ENDREGION}
    end else

    if Tipo='PRODUCAO' then
    begin
      {$REGION 'PedidoDeVendasComOrdemDeProducao1Click'}
      FormVendasFast.QY29.Close;
      FormVendasFast.QY29a.Close;
      FormVendasFast.QY29.ParamByName('codigo').AsInteger:=DM.TBVendasVED_CODIGO.Value;
      FormVendasFast.QY29a.ParamByName('codigo').AsInteger:=DM.TBVendasVED_CODIGO.Value;
      FormVendasFast.QY29.Open;
      FormVendasFast.QY29a.Open;
      FormVendasFast.frxReport29.Variables['USUARIO']:=QuotedStr(Apelido);
      FormVendasFast.frxReport29.Variables['HEADER1']:=QuotedStr(DM.TBEmpresaEMP_NOME.Value);
      FormVendasFast.frxReport29.Variables['HEADER2']:=QuotedStr(DM.TBEmpresaEMP_EMAIL.Value);
      FormVendasFast.frxReport29.Variables['HEADER3']:=QuotedStr(DM.TBEmpresaEMP_CNPJ.Value);
      FormVendasFast.frxReport29.Variables['HEADER4']:=QuotedStr(DM.TBEmpresaEMP_FONE1.Value);
      PDF:=ExportarFast(DM,FormVendasFast.frxReport29,FormVendasFast);
      {$ENDREGION}
    end else

    if Tipo='SEPARACAO' then
    begin
      {$REGION 'OrdemDeSeparacao1Click'}
      FormVendasFast.QY32.Close;
      FormVendasFast.QY32.SQL.Clear;
      FormVendasFast.QY32.SQL.Add(
        'select VEI_DESCRICAO||'+
        'iif(coalesce(VEI_COMPLEMENTO,'+QuotedStr('')+') <> '+QuotedStr('')+','+QuotedStr(' - ')+'||VEI_COMPLEMENTO,'+QuotedStr('')+')||'+
        'iif(coalesce(VEI_LOTE,'+QuotedStr('')+') <> '+QuotedStr('')+','+QuotedStr(' - Lote: ')+'||VEI_LOTE,'+QuotedStr('')+') as DESCRICAO, '+
        'PRO_LOCALIZACAO, VEI_PESO, VEI_PRODUTO, VEI_QUANTIDADE, VEI_SEQUENCIA, VEI_TIPO, VEI_UNIDADE, '+
        'VEI_VALORTOTAL, VEI_VALORUNIT, VED_CLIENTE, VED_CODIGO, VED_CONTATO, VED_DTEMISSAO, VED_DTSAIDA, VED_NFE, VED_NOME, '+
        'VED_OBSERVACOES, VED_TRANSPNOME, VED_TRANSPORTADORA, VED_VALORTOTAL, VED_VENDEDOR, VEN_NOME from VENDASITENS '+
        'left join VENDAS on VEI_VENDA=VED_CODIGO '+
        'left join VENDEDORES on VED_VENDEDOR=VEN_CODIGO '+
        'left join PRODUTOS on VEI_PRODUTO=PRO_CODIGO '+
        'where VED_CODIGO='+IntToStr(DM.TBVendasVED_CODIGO.Value)+' '+
        'order by VEN_NOME, VED_CODIGO, VEI_DESCRICAO');
      FormVendasFast.QY32.Open;
      FormVendasFast.frxReport32.Variables['TITULO']:=QuotedStr('Ordem de Separação');
      FormVendasFast.frxReport32.Variables['USUARIO']:=QuotedStr(Apelido);
      FormVendasFast.frxReport32.Variables['HEADER1']:=QuotedStr(DM.TBEmpresaEMP_NOME.Value);
      FormVendasFast.frxReport32.Variables['HEADER2']:=QuotedStr(DM.TBEmpresaEMP_FONE1.Value+' - '+DM.TBEmpresaEMP_EMAIL.Value);
      FormVendasFast.frxReport32.Variables['HEADER3']:=QuotedStr(DM.TBEmpresaEMP_CNPJ.Value);
      PDF:=ExportarFast(DM,FormVendasFast.frxReport32,FormVendasFast);
      {$ENDREGION}
    end else

    if Tipo='ETIQUETA' then
    begin
      {$REGION 'EtiquetaParaEmbalagemModelo21Click'}
      if DM.TBVendasVED_VOLUMES.Value<=0 then
      raise Exception.Create('Informe a quantidade de volumes no pedido para imprimir as etiquetas.');
      FormVendasFast.QY33.EmptyDataSet;
      for I:=1 to DM.TBVendasVED_VOLUMES.Value do
      begin
        FormVendasFast.QY33.Insert;
        FormVendasFast.QY33BAIRRO.Value:=DM.TBVendasVED_BAIRRO.Value;
        FormVendasFast.QY33CEP.Value:=DM.TBVendasVED_CEP.Value;
        FormVendasFast.QY33CIDADE.Value:=DM.TBVendasVED_CIDADE.Value+' - '+DM.TBVendasVED_ESTADO.Value+' CEP: '+DM.TBVendasVED_CEP.Value;
        FormVendasFast.QY33COMPLEMENTO.Value:=DM.TBVendasVED_COMPLEMENTO.Value;
        FormVendasFast.QY33ENDERECO.Value:=DM.TBVendasVED_ENDERECO.Value+', Nº: '+DM.TBVendasVED_NUMERO.Value;
        FormVendasFast.QY33NOME.Value:=DM.TBVendasVED_NOME.Value;
        if not DM.TBVendasVED_NFE.IsNull then
        FormVendasFast.QY33NOTA.Value:='NFe: '+IntToStr(DM.TBVendasVED_NFE.Value) else
        FormVendasFast.QY33NOTA.Value:='PEDIDO: '+IntToStr(DM.TBVendasVED_CODIGO.Value);
        FormVendasFast.QY33NOTA.Value:=FormVendasFast.QY33NOTA.Value+' - VOL.: '+AT(IntToStr(I),'0',3,taRight)+' de '+AT(DM.TBVendasVED_VOLUMES.Value.ToString,'0',3,taRight);
        FormVendasFast.QY33NUMERO.Value:=DM.TBVendasVED_NUMERO.Value;
        FormVendasFast.QY33TRANSPORTADORA.Value:=DM.TBVendasVED_TRANSPNOME.Value;
        FormVendasFast.QY33VOLUMES.Value:=IntToStr(DM.TBVendasVED_VOLUMES.Value);
        FormVendasFast.QY33VOLUMESNUM.Value:=DM.TBVendasVED_VOLUMESNUM.Value;
        FormVendasFast.QY33.Post;
      end;
      FormVendasFast.QY33.First;
      FormVendasFast.frxReport33.Variables['EMP_NOME']:=QuotedStr(DM.TBEmpresaEMP_NOME.Value);
      FormVendasFast.frxReport33.Variables['EMP_ENDERECO']:=QuotedStr(DM.TBEmpresaEMP_ENDERECO.Value+', Nº: '+DM.TBEmpresaEMP_NUMERO.Value);
      FormVendasFast.frxReport33.Variables['EMP_BAIRRO']:=QuotedStr(DM.TBEmpresaEMP_BAIRRO.Value);
      FormVendasFast.frxReport33.Variables['EMP_CIDADE']:=QuotedStr(DM.TBEmpresaEMP_CIDADE.Value+' - '+DM.TBEmpresaEMP_ESTADO.Value);
      FormVendasFast.frxReport33.Variables['EMP_CEP']:=QuotedStr(DM.TBEmpresaEMP_CEP.Value);
      PDF:=ExportarFast(DM,FormVendasFast.frxReport33,FormVendasFast);
      {$ENDREGION}
    end else
    raise Exception.Create('Tipo de impressão inválido: '+Tipo+'.');

    Result:=PDF;
  finally
    FreeAndNil(FormVendasFast);
  end;
end;

function Imprimir(DM: TDMFirenet; Req: THorseRequest): TJSONObject;
//op imprimir de firenet/vendas: VED_CODIGO e TIPO (ver o PDFVenda).
var
  VED_CODIGO: Integer;
  Tipo, Apelido: String;
begin
  try
    VED_CODIGO:=SoNumeros(Req.ContentFields.Field('VED_CODIGO').AsString);
    Tipo:=UpperCase(San(Req.ContentFields.Field('TIPO').AsString,3));
    Apelido:=ApelidoUsuario(Req);
    FormMain.Logar(PrefixLog+'(imprimir) '+Tipo+' '+VED_CODIGO.ToString+' por '+Apelido);
    Result:=RetornoOK(TJSONString.Create(PDFVenda(DM,VED_CODIGO,Tipo,Apelido)));

  except on ex:Exception do
    begin
      FormMain.Logar(PrefixLog+'(imprimir) exception: '+ex.Message);
      Result:=RetornoErro(ex.Message);
    end;
  end;
end;

function Relatorio(DM: TDMFirenet; Req: THorseRequest; Numero: Integer): TJSONObject;
//rel01..rel31: BitBtn1Click do VendasRel do Firenet (Numero = ComboBox1.ItemIndex + 1).
var
  FormVendasFast: TFormVendasFast;
  Where, Apelido, PDF: String;
  FS: TFormatSettings;
  Data: TDateTime;
  Edit1, Edit2, Edit3, Edit4, Edit5, Edit6, Edit7, Edit8, Edit9, Edit10, Edit11, Edit12, Edit13, Edit14, Edit15, Edit16, Edit17, Edit18, Edit19, Edit20, Edit21, Edit22, Edit23, Edit24, Edit25, Edit26, Edit27, Edit28, Edit29, Edit30, Edit31, Edit32,
  ComboBox2, ComboBox3, ComboBox4, ComboBox5, ComboBox6, ComboBox7, ComboBox8, ComboBox9,
  MaskEdit1, MaskEdit2: TCampoRel;

  function Campo(const Nome: String): TCampoRel;
  //valor do filtro com o nome do campo do form do Firenet (ItemIndex: Nome_IDX, usado so na tabela de preco).
  begin
    Result.Text:=Copy(Trim(Req.ContentFields.Field(Nome).AsString),1,100);
    Result.ItemIndex:=StrToIntDef(Req.ContentFields.Field(Nome+'_IDX').AsString,0);
  end;

begin
  FormVendasFast:=nil;
  PDF:='';
  try
    try
      if (Numero<1) or (Numero>31) then
      raise Exception.Create('Relatório inválido.');

      FS:=TFormatSettings.Create;
      FS.DateSeparator:='/';
      FS.ShortDateFormat:='dd/mm/yyyy';

      Edit1:=Campo('Edit1');
      Edit2:=Campo('Edit2');
      Edit3:=Campo('Edit3');
      Edit4:=Campo('Edit4');
      Edit5:=Campo('Edit5');
      Edit6:=Campo('Edit6');
      Edit7:=Campo('Edit7');
      Edit8:=Campo('Edit8');
      Edit9:=Campo('Edit9');
      Edit10:=Campo('Edit10');
      Edit11:=Campo('Edit11');
      Edit12:=Campo('Edit12');
      Edit13:=Campo('Edit13');
      Edit14:=Campo('Edit14');
      Edit15:=Campo('Edit15');
      Edit16:=Campo('Edit16');
      Edit17:=Campo('Edit17');
      Edit18:=Campo('Edit18');
      Edit19:=Campo('Edit19');
      Edit20:=Campo('Edit20');
      Edit21:=Campo('Edit21');
      Edit22:=Campo('Edit22');
      Edit23:=Campo('Edit23');
      Edit24:=Campo('Edit24');
      Edit25:=Campo('Edit25');
      Edit26:=Campo('Edit26');
      Edit27:=Campo('Edit27');
      Edit28:=Campo('Edit28');
      Edit29:=Campo('Edit29');
      Edit30:=Campo('Edit30');
      Edit31:=Campo('Edit31');
      Edit32:=Campo('Edit32');
      ComboBox2:=Campo('ComboBox2');
      ComboBox3:=Campo('ComboBox3');
      ComboBox4:=Campo('ComboBox4');
      ComboBox5:=Campo('ComboBox5');
      ComboBox6:=Campo('ComboBox6');
      ComboBox7:=Campo('ComboBox7');
      ComboBox8:=Campo('ComboBox8');
      ComboBox9:=Campo('ComboBox9');
      MaskEdit1:=Campo('MaskEdit1');
      MaskEdit2:=Campo('MaskEdit2');
      //quantidade (Edit7): so numeros, padrao 20 como no FormCreate do VendasRel.
      Edit7.Text:=IntToStr(StrToIntDef(Edit7.Text,20));
      if not TryStrToDate(MaskEdit1.Text,Data,FS) then
      raise Exception.Create('Informe a data inicial (dd/mm/aaaa).');
      if not TryStrToDate(MaskEdit2.Text,Data,FS) then
      raise Exception.Create('Informe a data final (dd/mm/aaaa).');

      Apelido:=ApelidoUsuario(Req);
      FormMain.Logar(PrefixLog+'(rel'+Format('%.2d',[Numero])+') '+MaskEdit1.Text+' a '+MaskEdit2.Text+' por '+Apelido);

      AbrirEmpresaParametros(DM);
      DM.TBTabPreco.Close;
      DM.TBTabPreco.ParamByName('codigo').AsInteger:=1;
      DM.TBTabPreco.Open;

      //---- BitBtn1Click do VendasRel do Firenet ----
      Where:='';
      //o formvendasq03 listava a venda com seus produtos e calcula o custo que teve na venda e a margem de lucro.
      //foi removido pra ver quem usava.. rsrs.
      case Numero-1 of
        00: begin
              {$REGION 'Análise valor de venda vs tabela de preço'}
              if Edit2.Text<>'' then Where:=Where+' and VED_VENDEDOR='+QuotedStr(Edit1.Text);
              if Edit4.Text<>'' then Where:=Where+' and VED_CLIENTE='+QuotedStr(Edit3.Text);
              if Edit6.Text<>'' then Where:=Where+' and PRO_GRUPO='+QuotedStr(Edit5.Text);
              if Edit9.Text<>'' then Where:=Where+' and VEI_PRODUTO='+QuotedStr(Edit8.Text);
              if ComboBox4.Text='ABERTAS' then Where:=Where+' and VED_STATUS='+QuotedStr('A');
              if ComboBox4.Text='CANCELADAS' then Where:=Where+' and VED_STATUS='+QuotedStr('C');
              if ComboBox4.Text='FINALIZADAS' then Where:=Where+' and VED_STATUS='+QuotedStr('F');
              if ComboBox4.Text='INUTILIZADAS' then Where:=Where+' and VED_STATUS='+QuotedStr('I');
              FormVendasFast:=CriarFormVendasFast(DM);
              FormVendasFast.QY16.Close;
              FormVendasFast.QY16.SQL.Clear;
              FormVendasFast.QY16.SQL.Add(
                'select VEI_PRODUTO, VEI_QUANTIDADE, VEI_VALORUNIT, VEI_VALORTOTAL, VEI_VENDA, GRU_DESCRICAO, PRO_NOME, PRO_GRUPO, '+
                'PRO_PRECOVENDA, PRO_PRECO1, PRO_PRECO2, PRO_PRECO3, PRO_PRECO4, PRO_PRECO5, PRO_PRECO6, VED_CODIGO, VED_DTEMISSAO, '+
                'VED_NOME, VED_TABELAPRECO, VED_VENDEDOR from VENDASITENS '+
                'left join VENDAS on VEI_VENDA=VED_CODIGO '+
                'left join PRODUTOS on VEI_PRODUTO=PRO_CODIGO '+
                'left join GRUPOS on PRO_GRUPO=GRU_CODIGO '+
                'where VED_DTEMISSAO between :datainicial and :datafinal '+Where+' '+
                'order by GRU_DESCRICAO, VEI_PRODUTO, VED_NOME, VED_CODIGO');
              FormVendasFast.QY16.ParamByName('datainicial').AsDate:=StrToDate(MaskEdit1.Text,FS);
              FormVendasFast.QY16.ParamByName('datafinal').AsDate:=StrToDate(MaskEdit2.Text,FS);
              FormVendasFast.QY16.Open;
              FormVendasFast.frxReport16.Variables['TITULO']:=QuotedStr('Análise valor venda vs tabela de preço');
              FormVendasFast.frxReport16.Variables['USUARIO']:=QuotedStr(Apelido);
              FormVendasFast.frxReport16.Variables['HEADER1']:=QuotedStr(DM.TBEmpresaEMP_NOME.Value);
              FormVendasFast.frxReport16.Variables['HEADER2']:=QuotedStr(DM.TBEmpresaEMP_FONE1.Value+' - '+DM.TBEmpresaEMP_EMAIL.Value);
              FormVendasFast.frxReport16.Variables['HEADER3']:=QuotedStr(DM.TBEmpresaEMP_CNPJ.Value);
              FormVendasFast.frxReport16.Variables['DATAINICIAL']:=QuotedStr(MaskEdit1.Text);
              FormVendasFast.frxReport16.Variables['DATAFINAL']:=QuotedStr(MaskEdit2.Text);
              FormVendasFast.frxReport16.Variables['VED_STATUS']:=QuotedStr(ComboBox4.Text);
              FormVendasFast.frxReport16.Variables['CLI_CODIGO']:=QuotedStr(Edit3.Text);
              FormVendasFast.frxReport16.Variables['CLI_NOME']:=QuotedStr(Edit4.Text);
              FormVendasFast.frxReport16.Variables['GRU_CODIGO']:=QuotedStr(Edit5.Text);
              FormVendasFast.frxReport16.Variables['GRU_DESCRICAO']:=QuotedStr(Edit6.Text);
              FormVendasFast.frxReport16.Variables['PRO_CODIGO']:=QuotedStr(Edit8.Text);
              FormVendasFast.frxReport16.Variables['PRO_NOME']:=QuotedStr(Edit9.Text);
              FormVendasFast.frxReport16.Variables['VEN_CODIGO']:=QuotedStr(Edit1.Text);
              FormVendasFast.frxReport16.Variables['VEN_NOME']:=QuotedStr(Edit2.Text);
              FormVendasFast.frxReport16.Variables['TABELA']:=QuotedStr(ComboBox3.Text);
              FormVendasFast.frxReport16.Variables['TABELA_IDX']:=QuotedStr(ComboBox3.ItemIndex.ToString);
              FormVendasFast.frxReport16.Variables['TABELA1']:=QuotedStr(DM.TBTabPrecoTAB_DESCRICAO1.Value);
              FormVendasFast.frxReport16.Variables['TABELA2']:=QuotedStr(DM.TBTabPrecoTAB_DESCRICAO2.Value);
              FormVendasFast.frxReport16.Variables['TABELA3']:=QuotedStr(DM.TBTabPrecoTAB_DESCRICAO3.Value);
              FormVendasFast.frxReport16.Variables['TABELA4']:=QuotedStr(DM.TBTabPrecoTAB_DESCRICAO4.Value);
              FormVendasFast.frxReport16.Variables['TABELA5']:=QuotedStr(DM.TBTabPrecoTAB_DESCRICAO5.Value);
              FormVendasFast.frxReport16.Variables['TABELA6']:=QuotedStr(DM.TBTabPrecoTAB_DESCRICAO6.Value);
              PDF:=ExportarFast(DM,FormVendasFast.frxReport16,FormVendasFast);
              FormVendasFast.Free;
              FormVendasFast:=nil;
              {$ENDREGION}
            end;
        01: begin
              {$REGION 'Comissões por vendedor analítico'}
              if Edit2.Text<>'' then Where:=Where+' and VED_VENDEDOR='+QuotedStr(Edit1.Text);
              if ComboBox4.Text='ABERTAS' then Where:=Where+' and VED_STATUS='+QuotedStr('A');
              if ComboBox4.Text='CANCELADAS' then Where:=Where+' and VED_STATUS='+QuotedStr('C');
              if ComboBox4.Text='FINALIZADAS' then Where:=Where+' and VED_STATUS='+QuotedStr('F');
              if ComboBox4.Text='INUTILIZADAS' then Where:=Where+' and VED_STATUS='+QuotedStr('I');
              FormVendasFast:=CriarFormVendasFast(DM);
              FormVendasFast.QY12.Close;
              FormVendasFast.QY12.SQL.Clear;
              FormVendasFast.QY12.SQL.Add(
                'select VED_CLIENTE, VED_CODIGO, VED_COMISSAO, VED_DTEMISSAO, VED_NOME, VED_STATUS, '+
                'VED_TOTALCOMISSAO, VED_TOTALITENS, VED_VENDEDOR, VEN_NOME from VENDAS '+
                'left join VENDEDORES on VED_VENDEDOR=VEN_CODIGO '+
                'where VED_DTEMISSAO between :datainicial and :datafinal and VED_ENTRADASAIDA=''S'' '+Where+' '+
                'order by VEN_NOME, VED_NOME, VED_CODIGO desc');
              FormVendasFast.QY12.ParamByName('datainicial').AsDate:=StrToDate(MaskEdit1.Text,FS);
              FormVendasFast.QY12.ParamByName('datafinal').AsDate:=StrToDate(MaskEdit2.Text,FS);
              FormVendasFast.QY12.Open;
              FormVendasFast.frxReport12.Variables['TITULO']:=QuotedStr('Comissões por vendedor analítico');
              FormVendasFast.frxReport12.Variables['USUARIO']:=QuotedStr(Apelido);
              FormVendasFast.frxReport12.Variables['HEADER1']:=QuotedStr(DM.TBEmpresaEMP_NOME.Value);
              FormVendasFast.frxReport12.Variables['HEADER2']:=QuotedStr(DM.TBEmpresaEMP_FONE1.Value+' - '+DM.TBEmpresaEMP_EMAIL.Value);
              FormVendasFast.frxReport12.Variables['HEADER3']:=QuotedStr(DM.TBEmpresaEMP_CNPJ.Value);
              FormVendasFast.frxReport12.Variables['DATAINICIAL']:=QuotedStr(MaskEdit1.Text);
              FormVendasFast.frxReport12.Variables['DATAFINAL']:=QuotedStr(MaskEdit2.Text);
              FormVendasFast.frxReport12.Variables['VED_STATUS']:=QuotedStr(ComboBox4.Text);
              FormVendasFast.frxReport12.Variables['VEN_CODIGO']:=QuotedStr(Edit1.Text);
              FormVendasFast.frxReport12.Variables['VEN_NOME']:=QuotedStr(Edit2.Text);
              PDF:=ExportarFast(DM,FormVendasFast.frxReport12,FormVendasFast);
              FormVendasFast.Free;
              FormVendasFast:=nil;
    
              {$ENDREGION}
            end;
        02: begin
              {$REGION 'Comissões por vendedor sintético'}
              if Edit2.Text<>'' then Where:=Where+' and VED_VENDEDOR='+QuotedStr(Edit1.Text);
              if ComboBox4.Text='ABERTAS' then Where:=Where+' and VED_STATUS='+QuotedStr('A');
              if ComboBox4.Text='CANCELADAS' then Where:=Where+' and VED_STATUS='+QuotedStr('C');
              if ComboBox4.Text='FINALIZADAS' then Where:=Where+' and VED_STATUS='+QuotedStr('F');
              if ComboBox4.Text='INUTILIZADAS' then Where:=Where+' and VED_STATUS='+QuotedStr('I');
              FormVendasFast:=CriarFormVendasFast(DM);
              FormVendasFast.QY11.Close;
              FormVendasFast.QY11.SQL.Clear;
              FormVendasFast.QY11.SQL.Add(
                'select VED_VENDEDOR, VEN_NOME, sum(VED_TOTALITENS) as TOTALITENS, '+
                'sum(VED_TOTALCOMISSAO) as TOTALCOMISSAO from VENDAS '+
                'left join VENDEDORES on VED_VENDEDOR=VEN_CODIGO '+
                'where VED_DTEMISSAO between :datainicial and :datafinal and VED_ENTRADASAIDA=''S'' '+Where+' '+
                'group by VED_VENDEDOR, VEN_NOME '+
                'order by VED_VENDEDOR, VEN_NOME');
              FormVendasFast.QY11.ParamByName('datainicial').AsDate:=StrToDate(MaskEdit1.Text,FS);
              FormVendasFast.QY11.ParamByName('datafinal').AsDate:=StrToDate(MaskEdit2.Text,FS);
              FormVendasFast.QY11.Open;
              FormVendasFast.frxReport11.Variables['TITULO']:=QuotedStr('Comissões no período sintético');
              FormVendasFast.frxReport11.Variables['USUARIO']:=QuotedStr(Apelido);
              FormVendasFast.frxReport11.Variables['HEADER1']:=QuotedStr(DM.TBEmpresaEMP_NOME.Value);
              FormVendasFast.frxReport11.Variables['HEADER2']:=QuotedStr(DM.TBEmpresaEMP_FONE1.Value+' - '+DM.TBEmpresaEMP_EMAIL.Value);
              FormVendasFast.frxReport11.Variables['HEADER3']:=QuotedStr(DM.TBEmpresaEMP_CNPJ.Value);
              FormVendasFast.frxReport11.Variables['DATAINICIAL']:=QuotedStr(MaskEdit1.Text);
              FormVendasFast.frxReport11.Variables['DATAFINAL']:=QuotedStr(MaskEdit2.Text);
              FormVendasFast.frxReport11.Variables['VED_STATUS']:=QuotedStr(ComboBox4.Text);
              FormVendasFast.frxReport11.Variables['VEN_CODIGO']:=QuotedStr(Edit1.Text);
              FormVendasFast.frxReport11.Variables['VEN_NOME']:=QuotedStr(Edit2.Text);
              PDF:=ExportarFast(DM,FormVendasFast.frxReport11,FormVendasFast);
              FormVendasFast.Free;
              FormVendasFast:=nil;
              {$ENDREGION}
            end;
        03: begin
              {$REGION 'Curva ABC clientes'}
              if Edit2.Text<>'' then Where:=Where+' and VED_VENDEDOR='+QuotedStr(Edit1.Text);
              if ComboBox4.Text='ABERTAS' then Where:=Where+' and VED_STATUS='+QuotedStr('A');
              if ComboBox4.Text='CANCELADAS' then Where:=Where+' and VED_STATUS='+QuotedStr('C');
              if ComboBox4.Text='FINALIZADAS' then Where:=Where+' and VED_STATUS='+QuotedStr('F');
              if ComboBox4.Text='INUTILIZADAS' then Where:=Where+' and VED_STATUS='+QuotedStr('I');
              if ComboBox8.Text='ENTRADA' then Where:=Where+' and VED_ENTRADASAIDA='+QuotedStr('E');
              if ComboBox8.Text='SAIDA' then Where:=Where+' and VED_ENTRADASAIDA='+QuotedStr('S');
              if ComboBox9.Text='SIM' then Where:=Where+' and NAT_DEVOLUCAO='+QuotedStr('S');
              if ComboBox9.Text='NAO' then Where:=Where+' and NAT_DEVOLUCAO='+QuotedStr('N');
              FormVendasFast:=CriarFormVendasFast(DM);
              FormVendasFast.QY25.Close;
              FormVendasFast.QY25.SQL.Clear;
              FormVendasFast.QY25.SQL.Add(
                'select VED_VENDEDOR, VEN_NOME, sum(VED_VALORTOTAL) as VALORTOTALVENDEDOR from VENDAS '+
                'left join VENDEDORES on VED_VENDEDOR=VEN_CODIGO '+
                'left join NATUREZAS on VED_CFOP=NAT_CODIGO '+
                'where VED_DTEMISSAO between :datainicial and :datafinal '+Where+' '+
                'group by VED_VENDEDOR, VEN_NOME order by VEN_NOME');
              FormVendasFast.QY25a.Close;
              FormVendasFast.QY25a.SQL.Clear;
              FormVendasFast.QY25a.SQL.Add(
                'select D3.VED_CLIENTE, D3.VED_NOME, D3.VED_VENDEDOR, D3.TOTALVENDA, D3.TOTALVENDAGERAL, D3.PERCENTUAL, D3.PERCENTUALACUMULADO, '+
                'case '+
                '  when D3.PERCENTUALACUMULADO <= 80 then ''A'' '+
                '  when D3.PERCENTUALACUMULADO <= 95 then ''B'' '+
                '  else ''C'' '+
                'end as CLASSE from ( '+
                '    select D2.VED_CLIENTE, D2.VED_NOME, D2.VED_VENDEDOR, D2.TOTALVENDA, D2.TOTALVENDAGERAL, D2.PERCENTUAL, '+
                '    sum(D2.PERCENTUAL) over (order by D2.PERCENTUAL desc) as PERCENTUALACUMULADO from ( '+
                '        select D1.VED_CLIENTE, D1.VED_NOME, D1.VED_VENDEDOR, D1.TOTALVENDA, sum(D1.TOTALVENDA) over() as TOTALVENDAGERAL, '+
                '        cast(D1.TOTALVENDA as numeric (15,4)) / cast(sum(D1.TOTALVENDA) over() as numeric (15,4)) * 100 as PERCENTUAL from ( '+
                '            select VED_CLIENTE, VED_NOME, VED_VENDEDOR, sum(VED_VALORTOTAL) as TOTALVENDA from VENDAS '+
                '            left join NATUREZAS on VED_CFOP=NAT_CODIGO '+
                '            where VED_DTEMISSAO between :datainicial and :datafinal and VED_VENDEDOR=:VED_VENDEDOR '+Where+' '+
                '            group by VED_VENDEDOR, VED_CLIENTE, VED_NOME '+
                '            order by VED_VENDEDOR, 4 desc) D1) D2) D3');
              FormVendasFast.QY25.ParamByName('datainicial').AsDate:=StrToDate(MaskEdit1.Text,FS);
              FormVendasFast.QY25.ParamByName('datafinal').AsDate:=StrToDate(MaskEdit2.Text,FS);
              FormVendasFast.QY25a.ParamByName('datainicial').AsDate:=StrToDate(MaskEdit1.Text,FS);
              FormVendasFast.QY25a.ParamByName('datafinal').AsDate:=StrToDate(MaskEdit2.Text,FS);
              FormVendasFast.QY25.Open;
              FormVendasFast.QY25a.Open;
              FormVendasFast.frxReport25.Variables['TITULO']:=QuotedStr('Curva ABC Clientes');
              FormVendasFast.frxReport25.Variables['USUARIO']:=QuotedStr(Apelido);
              FormVendasFast.frxReport25.Variables['HEADER1']:=QuotedStr(DM.TBEmpresaEMP_NOME.Value);
              FormVendasFast.frxReport25.Variables['HEADER2']:=QuotedStr(DM.TBEmpresaEMP_FONE1.Value+' - '+DM.TBEmpresaEMP_EMAIL.Value);
              FormVendasFast.frxReport25.Variables['HEADER3']:=QuotedStr(DM.TBEmpresaEMP_CNPJ.Value);
              FormVendasFast.frxReport25.Variables['DATAINICIAL']:=QuotedStr(MaskEdit1.Text);
              FormVendasFast.frxReport25.Variables['DATAFINAL']:=QuotedStr(MaskEdit2.Text);
              FormVendasFast.frxReport25.Variables['VED_STATUS']:=QuotedStr(ComboBox4.Text);
              FormVendasFast.frxReport25.Variables['VED_ENTRADASAIDA']:=QuotedStr(ComboBox8.Text);
              FormVendasFast.frxReport25.Variables['VEN_CODIGO']:=QuotedStr(Edit1.Text);
              FormVendasFast.frxReport25.Variables['VEN_NOME']:=QuotedStr(Edit2.Text);
              FormVendasFast.frxReport25.Variables['NAT_DEVOLUCAO']:=QuotedStr(ComboBox9.Text);
              PDF:=ExportarFast(DM,FormVendasFast.frxReport25,FormVendasFast);
              FormVendasFast.Free;
              FormVendasFast:=nil;
              {$ENDREGION}
            end;
        04: begin
              {$REGION 'Curva ABC produtos'}
              //1: ordenar os itens pelo valor total de forma decrescente.                   //
              //2: calcular o valor total de todas as vendas.                                //
              //3: calcular o percentual que cada item representa sobre o total geral.       //
              //4: calcular o percentual acumulado.                                          //
              //5: definir os critérios para classificar os produtos.                        //
              if Edit16.Text<>'' then Where:=Where+' and PRO_FAMILIA='+QuotedStr(Edit15.Text);
              if Edit6.Text<>'' then Where:=Where+' and PRO_GRUPO='+QuotedStr(Edit5.Text);
              if ComboBox4.Text='ABERTAS' then Where:=Where+' and VED_STATUS='+QuotedStr('A');
              if ComboBox4.Text='CANCELADAS' then Where:=Where+' and VED_STATUS='+QuotedStr('C');
              if ComboBox4.Text='FINALIZADAS' then Where:=Where+' and VED_STATUS='+QuotedStr('F');
              if ComboBox4.Text='INUTILIZADAS' then Where:=Where+' and VED_STATUS='+QuotedStr('I');
              if ComboBox8.Text='ENTRADA' then Where:=Where+' and VED_ENTRADASAIDA='+QuotedStr('E');
              if ComboBox8.Text='SAIDA' then Where:=Where+' and VED_ENTRADASAIDA='+QuotedStr('S');
              if ComboBox9.Text='SIM' then Where:=Where+' and NAT_DEVOLUCAO='+QuotedStr('S');
              if ComboBox9.Text='NAO' then Where:=Where+' and NAT_DEVOLUCAO='+QuotedStr('N');
              FormVendasFast:=CriarFormVendasFast(DM);
              FormVendasFast.QY24.Close;
              FormVendasFast.QY24.SQL.Clear;
              FormVendasFast.QY24.SQL.Add(
                'select D3.VEI_PRODUTO, D3.QTDEVENDIDA, D3.VALORTOTALITEM, D3.TOTALGERAL, D3.PERCENTUAL, D3.PERCENTUALACUMULADO, D3.TOTALCUSTO, '+
                'D3.PRECOVENDAMEDIO, D3.PRO_NOME, D3.PRO_FAMILIA, D3.PRO_GRUPO, D3.PRO_PRECOCUSTO, D3.PRO_PRECOVENDA, D3.PRO_UNIDADE, '+
                'case '+
                '  when D3.PERCENTUALACUMULADO <= 80 then ''A'' '+
                '  when D3.PERCENTUALACUMULADO <= 95 then ''B'' '+
                '  else ''C'' '+
                'end as CLASSE '+
                'from ( '+
                '    select D2.VEI_PRODUTO, D2.QTDEVENDIDA, D2.VALORTOTALITEM, D2.TOTALGERAL, D2.PERCENTUAL, D2.PRO_NOME, D2.PRO_FAMILIA, '+
                '    D2.PRO_GRUPO, D2.PRO_PRECOCUSTO, D2.PRO_PRECOVENDA, D2.PRO_UNIDADE, D2.TOTALCUSTO, D2.PRECOVENDAMEDIO, '+
                '    sum(D2.PERCENTUAL) over (order by D2.PERCENTUAL desc) as PERCENTUALACUMULADO '+
                '    from ( '+
                '        select D1.VEI_PRODUTO, D1.QTDEVENDIDA, D1.VALORTOTALITEM, D1.PRO_NOME, D1.PRO_FAMILIA, D1.PRO_GRUPO, D1.PRO_PRECOCUSTO, '+
                '        D1.PRO_PRECOVENDA, D1.PRO_UNIDADE, '+
                '        cast(D1.VALORTOTALITEM as numeric(15,4)) / cast(D1.QTDEVENDIDA as numeric(15,4)) as PRECOVENDAMEDIO, '+
                '        cast(D1.QTDEVENDIDA as numeric(15,4)) * cast(D1.PRO_PRECOCUSTO as numeric(15,4)) as TOTALCUSTO, '+
                '        sum(D1.VALORTOTALITEM) over() as TOTALGERAL, '+
                '        cast(D1.VALORTOTALITEM as numeric (15,4)) / cast(sum(D1.VALORTOTALITEM) over() as numeric (15,4)) * 100 as PERCENTUAL '+
                '        from ( '+
                '            select VEI_PRODUTO, sum(VEI_QUANTIDADE) as QTDEVENDIDA, sum(VEI_VALORTOTAL) as VALORTOTALITEM, PRO_NOME, PRO_FAMILIA, '+
                '            PRO_GRUPO, PRO_PRECOCUSTO, PRO_PRECOVENDA, PRO_UNIDADE from VENDASITENS '+
                '            left join VENDAS on VEI_VENDA=VED_CODIGO '+
                '            left join NATUREZAS on VED_CFOP=NAT_CODIGO '+
                '            left join PRODUTOS on VEI_PRODUTO=PRO_CODIGO '+
                '            where VED_DTEMISSAO between :datainicial and :datafinal '+Where+' '+
                '            group by VEI_PRODUTO, PRO_NOME, PRO_FAMILIA, PRO_GRUPO, PRO_PRECOCUSTO, PRO_PRECOVENDA, PRO_UNIDADE '+
                '            order by 2 desc) D1) D2) D3');
              FormVendasFast.QY24.ParamByName('datainicial').AsDate:=StrToDate(MaskEdit1.Text,FS);
              FormVendasFast.QY24.ParamByName('datafinal').AsDate:=StrToDate(MaskEdit2.Text,FS);
              FormVendasFast.QY24.Open;
              FormVendasFast.frxReport24.Variables['TITULO']:=QuotedStr('Curva ABC Produtos');
              FormVendasFast.frxReport24.Variables['USUARIO']:=QuotedStr(Apelido);
              FormVendasFast.frxReport24.Variables['HEADER1']:=QuotedStr(DM.TBEmpresaEMP_NOME.Value);
              FormVendasFast.frxReport24.Variables['HEADER2']:=QuotedStr(DM.TBEmpresaEMP_FONE1.Value+' - '+DM.TBEmpresaEMP_EMAIL.Value);
              FormVendasFast.frxReport24.Variables['HEADER3']:=QuotedStr(DM.TBEmpresaEMP_CNPJ.Value);
              FormVendasFast.frxReport24.Variables['DATAINICIAL']:=QuotedStr(MaskEdit1.Text);
              FormVendasFast.frxReport24.Variables['DATAFINAL']:=QuotedStr(MaskEdit2.Text);
              FormVendasFast.frxReport24.Variables['VED_STATUS']:=QuotedStr(ComboBox4.Text);
              FormVendasFast.frxReport24.Variables['VED_ENTRADASAIDA']:=QuotedStr(ComboBox8.Text);
              FormVendasFast.frxReport24.Variables['GRU_CODIGO']:=QuotedStr(Edit5.Text);
              FormVendasFast.frxReport24.Variables['GRU_DESCRICAO']:=QuotedStr(Edit6.Text);
              FormVendasFast.frxReport24.Variables['FAM_CODIGO']:=QuotedStr(Edit15.Text);
              FormVendasFast.frxReport24.Variables['FAM_DESCRICAO']:=QuotedStr(Edit16.Text);
              FormVendasFast.frxReport24.Variables['NAT_DEVOLUCAO']:=QuotedStr(ComboBox9.Text);
              PDF:=ExportarFast(DM,FormVendasFast.frxReport24,FormVendasFast);
              FormVendasFast.Free;
              FormVendasFast:=nil;
              {$ENDREGION}
            end;
        05: begin
              {$REGION 'Frequencia de vendas mensal por vendedor'}
              if Edit4.Text<>'' then Where:=Where+' and VED_CLIENTE='+QuotedStr(Edit3.Text);
              if Edit2.Text<>'' then Where:=Where+' and VED_VENDEDOR='+QuotedStr(Edit1.Text);
              if Edit22.Text<>'' then Where:=Where+' and CLI_ATIVIDADE='+QuotedStr(Edit21.Text);
              if Edit24.Text<>'' then Where:=Where+' and CLI_LOCALTRABALHO='+QuotedStr(Edit23.Text);
              if ComboBox4.Text='ABERTAS' then Where:=Where+' and VED_STATUS='+QuotedStr('A');
              if ComboBox4.Text='CANCELADAS' then Where:=Where+' and VED_STATUS='+QuotedStr('C');
              if ComboBox4.Text='FINALIZADAS' then Where:=Where+' and VED_STATUS='+QuotedStr('F');
              if ComboBox4.Text='INUTILIZADAS' then Where:=Where+' and VED_STATUS='+QuotedStr('I');
              FormVendasFast:=CriarFormVendasFast(DM);
              FormVendasFast.QY27.Close;
              FormVendasFast.QY27.SQL.Clear;
              FormVendasFast.QY27.SQL.Add(
                'select CLI_CODIGO, CLI_NOME, VED_VENDEDOR, VEN_NOME, '+
                'sum(VED_VALORTOTAL) as TOTAL, '+
                'sum(decode(extract(MONTH from VED_DTEMISSAO),1,VED_VALORTOTAL,0)) as JANEIRO, '+
                'sum(decode(extract(MONTH from VED_DTEMISSAO),2,VED_VALORTOTAL,0)) as FEVEREIRO, '+
                'sum(decode(extract(MONTH from VED_DTEMISSAO),3,VED_VALORTOTAL,0)) as MARCO, '+
                'sum(decode(extract(MONTH from VED_DTEMISSAO),4,VED_VALORTOTAL,0)) as ABRIL, '+
                'sum(decode(extract(MONTH from VED_DTEMISSAO),5,VED_VALORTOTAL,0)) as MAIO, '+
                'sum(decode(extract(MONTH from VED_DTEMISSAO),6,VED_VALORTOTAL,0)) as JUNHO, '+
                'sum(decode(extract(MONTH from VED_DTEMISSAO),7,VED_VALORTOTAL,0)) as JULHO, '+
                'sum(decode(extract(MONTH from VED_DTEMISSAO),8,VED_VALORTOTAL,0)) as AGOSTO, '+
                'sum(decode(extract(MONTH from VED_DTEMISSAO),9,VED_VALORTOTAL,0)) as SETEMBRO, '+
                'sum(decode(extract(MONTH from VED_DTEMISSAO),10,VED_VALORTOTAL,0)) as OUTUBRO, '+
                'sum(decode(extract(MONTH from VED_DTEMISSAO),11,VED_VALORTOTAL,0)) as NOVEMBRO, '+
                'sum(decode(extract(MONTH from VED_DTEMISSAO),12,VED_VALORTOTAL,0)) as DEZEMBRO '+
                'from CLIENTES '+
                'left join VENDAS on CLI_CODIGO=VED_CLIENTE '+
                'left join VENDEDORES on VED_VENDEDOR=VEN_CODIGO '+
                'where VED_DTEMISSAO between :datainicial and :datafinal '+Where+' '+
                'group by VED_VENDEDOR, VEN_NOME, CLI_CODIGO, CLI_NOME '+
                'order by VEN_NOME, TOTAL desc, CLI_NOME');
              FormVendasFast.QY27.ParamByName('datainicial').AsDate:=StrToDate(MaskEdit1.Text,FS);
              FormVendasFast.QY27.ParamByName('datafinal').AsDate:=StrToDate(MaskEdit2.Text,FS);
              FormVendasFast.QY27.Open;
              FormVendasFast.frxReport27.Variables['TITULO']:=QuotedStr('Frequência de vendas mensal por vendedor');
              FormVendasFast.frxReport27.Variables['USUARIO']:=QuotedStr(Apelido);
              FormVendasFast.frxReport27.Variables['HEADER1']:=QuotedStr(DM.TBEmpresaEMP_NOME.Value);
              FormVendasFast.frxReport27.Variables['HEADER2']:=QuotedStr(DM.TBEmpresaEMP_FONE1.Value+' - '+DM.TBEmpresaEMP_EMAIL.Value);
              FormVendasFast.frxReport27.Variables['HEADER3']:=QuotedStr(DM.TBEmpresaEMP_CNPJ.Value);
              FormVendasFast.frxReport27.Variables['DATAINICIAL']:=QuotedStr(MaskEdit1.Text);
              FormVendasFast.frxReport27.Variables['DATAFINAL']:=QuotedStr(MaskEdit2.Text);
              FormVendasFast.frxReport27.Variables['VED_STATUS']:=QuotedStr(ComboBox4.Text);
              FormVendasFast.frxReport27.Variables['CLI_CODIGO']:=QuotedStr(Edit3.Text);
              FormVendasFast.frxReport27.Variables['CLI_NOME']:=QuotedStr(Edit4.Text);
              FormVendasFast.frxReport27.Variables['CLI_LOCALTRABALHO']:=QuotedStr(Edit23.Text);
              FormVendasFast.frxReport27.Variables['LCA_DESCRICAO']:=QuotedStr(Edit24.Text);
              FormVendasFast.frxReport27.Variables['VEN_CODIGO']:=QuotedStr(Edit1.Text);
              FormVendasFast.frxReport27.Variables['VEN_NOME']:=QuotedStr(Edit2.Text);
              FormVendasFast.frxReport27.Variables['ATI_CODIGO']:=QuotedStr(Edit21.Text);
              FormVendasFast.frxReport27.Variables['ATI_DESCRICAO']:=QuotedStr(Edit22.Text);
              PDF:=ExportarFast(DM,FormVendasFast.frxReport27,FormVendasFast);
              FormVendasFast.Free;
              FormVendasFast:=nil;
              {$ENDREGION}
            end;
        06: begin
              {$REGION 'Frequencia de vendas por vendedor'}
              if Edit2.Text<>'' then Where:=Where+' and VED_VENDEDOR='+QuotedStr(Edit1.Text);
              if Edit4.Text<>'' then Where:=Where+' and VED_CLIENTE='+QuotedStr(Edit3.Text);
              if ComboBox4.Text='ABERTAS' then Where:=Where+' and VED_STATUS='+QuotedStr('A');
              if ComboBox4.Text='CANCELADAS' then Where:=Where+' and VED_STATUS='+QuotedStr('C');
              if ComboBox4.Text='FINALIZADAS' then Where:=Where+' and VED_STATUS='+QuotedStr('F');
              if ComboBox4.Text='INUTILIZADAS' then Where:=Where+' and VED_STATUS='+QuotedStr('I');
              FormVendasFast:=CriarFormVendasFast(DM);
              FormVendasFast.QY23.Close;
              FormVendasFast.QY23.SQL.Clear;
              FormVendasFast.QY23.SQL.Add(
                'with DADOS as ( '+
                '    select '+
                '    atual.VED_CLIENTE, '+
                '    atual.VED_VENDEDOR, '+
                '    cli.CLI_NOME, '+
                '    ven.VEN_NOME, '+
                '    avg(datediff(day, anterior.VED_DTEMISSAO, atual.VED_DTEMISSAO)) as INTERVALOMEDIO, '+
                '    count(atual.VED_CODIGO) as QTDEVEZES, '+
                '    max(atual.VED_DTEMISSAO) as MAISRECENTE '+
                '    from ( '+
                '        select '+
                '        VED_CODIGO, '+
                '        (select first(1) V2.VED_CODIGO from VENDAS V2 '+
                '           where V2.VED_CLIENTE = V1.VED_CLIENTE and V2.VED_DTEMISSAO < V1.VED_DTEMISSAO '+
                '           order by V2.VED_DTEMISSAO desc) as VED_CODIGO_ANTERIOR '+
                '        from VENDAS V1 where VED_DTEMISSAO between :datainicial and :datafinal '+Where+' ) A '+
                '    join VENDAS anterior on anterior.VED_CODIGO = A.VED_CODIGO_ANTERIOR '+
                '    join VENDAS atual on atual.VED_CODIGO = A.VED_CODIGO '+
                '    left join CLIENTES cli on atual.VED_CLIENTE=cli.CLI_CODIGO '+
                '    left join VENDEDORES ven on atual.VED_VENDEDOR=ven.VEN_CODIGO '+
                '    group by atual.VED_VENDEDOR, ven.VEN_NOME, atual.VED_CLIENTE, cli.CLI_NOME '+
                ') '+
                'select '+
                '    VED_VENDEDOR, VEN_NOME, VED_CLIENTE, CLI_NOME, INTERVALOMEDIO, QTDEVEZES, MAISRECENTE, '+
                '    MAISRECENTE + INTERVALOMEDIO as PROXIMAVENDA, '+
                '    case '+
                '        when MAISRECENTE + INTERVALOMEDIO < current_date then ''SIM'' '+
                '        else ''NAO'' '+
                '    end as ATRASADO, '+
                '    current_date - (MAISRECENTE + INTERVALOMEDIO) as DIASATRASO '+
                'from DADOS '+
                'where QTDEVEZES >= :quantidade_minima '+
                'order by VEN_NOME, CLI_NOME');
              FormVendasFast.QY23.ParamByName('datainicial').AsDate:=StrToDate(MaskEdit1.Text,FS);
              FormVendasFast.QY23.ParamByName('datafinal').AsDate:=StrToDate(MaskEdit2.Text,FS);
              FormVendasFast.QY23.ParamByName('quantidade_minima').asInteger:=StrToInt(Edit7.Text);
              FormVendasFast.QY23.Open;
              FormVendasFast.frxReport23.Variables['TITULO']:=QuotedStr('Frequência de vendas por vendedor');
              FormVendasFast.frxReport23.Variables['USUARIO']:=QuotedStr(Apelido);
              FormVendasFast.frxReport23.Variables['HEADER1']:=QuotedStr(DM.TBEmpresaEMP_NOME.Value);
              FormVendasFast.frxReport23.Variables['HEADER2']:=QuotedStr(DM.TBEmpresaEMP_FONE1.Value+' - '+DM.TBEmpresaEMP_EMAIL.Value);
              FormVendasFast.frxReport23.Variables['HEADER3']:=QuotedStr(DM.TBEmpresaEMP_CNPJ.Value);
              FormVendasFast.frxReport23.Variables['DATAINICIAL']:=QuotedStr(MaskEdit1.Text);
              FormVendasFast.frxReport23.Variables['DATAFINAL']:=QuotedStr(MaskEdit2.Text);
              FormVendasFast.frxReport23.Variables['VED_STATUS']:=QuotedStr(ComboBox4.Text);
              FormVendasFast.frxReport23.Variables['CLI_CODIGO']:=QuotedStr(Edit3.Text);
              FormVendasFast.frxReport23.Variables['CLI_NOME']:=QuotedStr(Edit4.Text);
              FormVendasFast.frxReport23.Variables['VEN_CODIGO']:=QuotedStr(Edit1.Text);
              FormVendasFast.frxReport23.Variables['VEN_NOME']:=QuotedStr(Edit2.Text);
              FormVendasFast.frxReport23.Variables['QTDE_MINIMA']:=QuotedStr(Edit7.Text);
              PDF:=ExportarFast(DM,FormVendasFast.frxReport23,FormVendasFast);
              FormVendasFast.Free;
              FormVendasFast:=nil;
              {$ENDREGION}
            end;
        07: begin
              {$REGION 'Frequencia de vendas sem agrupamento'}
              if Edit2.Text<>'' then Where:=Where+' and VED_VENDEDOR='+QuotedStr(Edit1.Text);
              if Edit4.Text<>'' then Where:=Where+' and VED_CLIENTE='+QuotedStr(Edit3.Text);
              if ComboBox4.Text='ABERTAS' then Where:=Where+' and VED_STATUS='+QuotedStr('A');
              if ComboBox4.Text='CANCELADAS' then Where:=Where+' and VED_STATUS='+QuotedStr('C');
              if ComboBox4.Text='FINALIZADAS' then Where:=Where+' and VED_STATUS='+QuotedStr('F');
              if ComboBox4.Text='INUTILIZADAS' then Where:=Where+' and VED_STATUS='+QuotedStr('I');
              FormVendasFast:=CriarFormVendasFast(DM);
              FormVendasFast.QY26.Close;
              FormVendasFast.QY26.SQL.Clear;
              FormVendasFast.QY26.SQL.Add(
                'with DADOS as ( '+
                '    select '+
                '    atual.VED_CLIENTE, '+
                '    cli.CLI_NOME, '+
                '    avg(datediff(day, anterior.VED_DTEMISSAO, atual.VED_DTEMISSAO)) as INTERVALOMEDIO, '+
                '    count(atual.VED_CODIGO) as QTDEVEZES, '+
                '    max(atual.VED_DTEMISSAO) as MAISRECENTE '+
                '    from ( '+
                '        select '+
                '        VED_CODIGO, '+
                '        (select first(1) V2.VED_CODIGO from VENDAS V2 '+
                '           where V2.VED_CLIENTE = V1.VED_CLIENTE and V2.VED_DTEMISSAO < V1.VED_DTEMISSAO '+
                '           order by V2.VED_DTEMISSAO desc) as VED_CODIGO_ANTERIOR '+
                '        from VENDAS V1 where VED_DTEMISSAO between :datainicial and :datafinal '+Where+' ) A '+
                '    join VENDAS anterior on anterior.VED_CODIGO = A.VED_CODIGO_ANTERIOR '+
                '    join VENDAS atual on atual.VED_CODIGO = A.VED_CODIGO '+
                '    left join CLIENTES cli on atual.VED_CLIENTE=cli.CLI_CODIGO '+
                '    group by atual.VED_CLIENTE, cli.CLI_NOME '+
                ') '+
                'select '+
                '    VED_CLIENTE, CLI_NOME, INTERVALOMEDIO, QTDEVEZES, MAISRECENTE, '+
                '    MAISRECENTE + INTERVALOMEDIO as PROXIMAVENDA, '+
                '    case '+
                '        when MAISRECENTE + INTERVALOMEDIO < current_date then ''SIM'' '+
                '        else ''NAO'' '+
                '    end as ATRASADO, '+
                '    current_date - (MAISRECENTE + INTERVALOMEDIO) as DIASATRASO '+
                'from DADOS '+
                'where QTDEVEZES >= :quantidade_minima '+
                'order by CLI_NOME');
              FormVendasFast.QY26.ParamByName('datainicial').AsDate:=StrToDate(MaskEdit1.Text,FS);
              FormVendasFast.QY26.ParamByName('datafinal').AsDate:=StrToDate(MaskEdit2.Text,FS);
              FormVendasFast.QY26.ParamByName('quantidade_minima').asInteger:=StrToInt(Edit7.Text);
              FormVendasFast.QY26.Open;
              FormVendasFast.frxReport26.Variables['TITULO']:=QuotedStr('Frequência de vendas sem agrupamento');
              FormVendasFast.frxReport26.Variables['USUARIO']:=QuotedStr(Apelido);
              FormVendasFast.frxReport26.Variables['HEADER1']:=QuotedStr(DM.TBEmpresaEMP_NOME.Value);
              FormVendasFast.frxReport26.Variables['HEADER2']:=QuotedStr(DM.TBEmpresaEMP_FONE1.Value+' - '+DM.TBEmpresaEMP_EMAIL.Value);
              FormVendasFast.frxReport26.Variables['HEADER3']:=QuotedStr(DM.TBEmpresaEMP_CNPJ.Value);
              FormVendasFast.frxReport26.Variables['DATAINICIAL']:=QuotedStr(MaskEdit1.Text);
              FormVendasFast.frxReport26.Variables['DATAFINAL']:=QuotedStr(MaskEdit2.Text);
              FormVendasFast.frxReport26.Variables['VED_STATUS']:=QuotedStr(ComboBox4.Text);
              FormVendasFast.frxReport26.Variables['QTDE_MINIMA']:=QuotedStr(Edit7.Text);
              FormVendasFast.frxReport26.Variables['CLI_CODIGO']:=QuotedStr(Edit3.Text);
              FormVendasFast.frxReport26.Variables['CLI_NOME']:=QuotedStr(Edit4.Text);
              FormVendasFast.frxReport26.Variables['VEN_CODIGO']:=QuotedStr(Edit1.Text);
              FormVendasFast.frxReport26.Variables['VEN_NOME']:=QuotedStr(Edit2.Text);
              PDF:=ExportarFast(DM,FormVendasFast.frxReport26,FormVendasFast);
              FormVendasFast.Free;
              FormVendasFast:=nil;
              {$ENDREGION}
            end;
        08: begin
              {$REGION 'Margem bruta'}
              if Edit2.Text<>'' then Where:=Where+' and VED_VENDEDOR='+QuotedStr(Edit1.Text);
              if Edit9.Text<>'' then Where:=Where+' and VEI_PRODUTO='+QuotedStr(Edit8.Text);
              if ComboBox4.Text='ABERTAS' then Where:=Where+' and VED_STATUS='+QuotedStr('A');
              if ComboBox4.Text='CANCELADAS' then Where:=Where+' and VED_STATUS='+QuotedStr('C');
              if ComboBox4.Text='FINALIZADAS' then Where:=Where+' and VED_STATUS='+QuotedStr('F');
              if ComboBox4.Text='INUTILIZADAS' then Where:=Where+' and VED_STATUS='+QuotedStr('I');
              FormVendasFast:=CriarFormVendasFast(DM);
              FormVendasFast.QY28.Close;
              FormVendasFast.QY28.SQL.Clear;
              FormVendasFast.QY28.SQL.Add(
                'select C.VEI_PRODUTO, C.QTDE, C.VALORTOTAL, C.VALORCOMISSAO, C.VALORUNIT, C.PRECOCUSTO, C.PRO_NOME, '+
                'C.CUSTOTOTAL, C.MARGEM, iif(C.CUSTOTOTAL > 0, cast((C.MARGEM * 100) / C.CUSTOTOTAL as numeric(15,2)), 0) as MARGEMPORC '+
                'from ( '+
                '    select B.VEI_PRODUTO, B.QTDE, B.VALORTOTAL, B.VALORCOMISSAO, B.VALORUNIT, B.PRECOCUSTO, '+
                '    B.PRO_NOME, B.CUSTOTOTAL, cast(B.VALORTOTAL - B.CUSTOTOTAL as numeric(15,2)) as MARGEM '+
                '    from ( '+
                '        select A.VEI_PRODUTO, A.QTDE, A.VALORTOTAL, A.VALORCOMISSAO, A.VALORUNIT, A.PRECOCUSTO, '+
                '        A.PRO_NOME, cast(A.QTDE as numeric(15,4)) * cast(a.PRECOCUSTO as numeric(15,2)) as CUSTOTOTAL '+
                '        from ( '+
                '            select VEI_PRODUTO, PRO_NOME, '+
                '            sum(cast(VEI_QUANTIDADE as numeric(15,4))) as QTDE, '+
                '            sum(cast(VEI_VALORTOTAL as numeric(15,2))) as VALORTOTAL, '+
                '            sum(cast(VEI_VALORCOMISSAO as numeric(15,2))) as VALORCOMISSAO, '+
                '            avg(cast(VEI_VALORUNIT as numeric(15,2))) as VALORUNIT, '+
                '            avg(cast(VEI_PRECOCUSTO as numeric(15,2))) as PRECOCUSTO '+
                '            from VENDASITENS '+
                '            left join VENDAS on VEI_VENDA=VED_CODIGO '+
                '            left join PRODUTOS on VEI_PRODUTO=PRO_CODIGO '+
                '            where VED_DTEMISSAO between :datainicial and :datafinal '+Where+' '+
                '            group by VEI_PRODUTO, PRO_NOME '+
                '            order by VEI_PRODUTO) A) B) C');
              FormVendasFast.QY28.ParamByName('datainicial').AsDate:=StrToDate(MaskEdit1.Text,FS);
              FormVendasFast.QY28.ParamByName('datafinal').AsDate:=StrToDate(MaskEdit2.Text,FS);
              FormVendasFast.QY28.Open;
              FormVendasFast.frxReport28.Variables['TITULO']:=QuotedStr('Margem bruta');
              FormVendasFast.frxReport28.Variables['USUARIO']:=QuotedStr(Apelido);
              FormVendasFast.frxReport28.Variables['HEADER1']:=QuotedStr(DM.TBEmpresaEMP_NOME.Value);
              FormVendasFast.frxReport28.Variables['HEADER2']:=QuotedStr(DM.TBEmpresaEMP_FONE1.Value+' - '+DM.TBEmpresaEMP_EMAIL.Value);
              FormVendasFast.frxReport28.Variables['HEADER3']:=QuotedStr(DM.TBEmpresaEMP_CNPJ.Value);
              FormVendasFast.frxReport28.Variables['DATAINICIAL']:=QuotedStr(MaskEdit1.Text);
              FormVendasFast.frxReport28.Variables['DATAFINAL']:=QuotedStr(MaskEdit2.Text);
              FormVendasFast.frxReport28.Variables['VED_STATUS']:=QuotedStr(ComboBox4.Text);
              FormVendasFast.frxReport28.Variables['VEN_CODIGO']:=QuotedStr(Edit1.Text);
              FormVendasFast.frxReport28.Variables['VEN_NOME']:=QuotedStr(Edit2.Text);
              FormVendasFast.frxReport28.Variables['PRO_CODIGO']:=QuotedStr(Edit8.Text);
              FormVendasFast.frxReport28.Variables['PRO_NOME']:=QuotedStr(Edit9.Text);
              PDF:=ExportarFast(DM,FormVendasFast.frxReport28,FormVendasFast);
              FormVendasFast.Free;
              FormVendasFast:=nil;
              {$ENDREGION}
            end;
        09: begin
              {$REGION 'Melhores clientes por item vendido'}
              //este relatório só faz sentido se utilizar somente uma das opções... grupo ou produto.
              if Edit6.Text<>'' then Where:=' and GRU_CODIGO='+QuotedStr(Edit5.Text);
              if Edit9.Text<>'' then Where:=Where+' and VEI_PRODUTO='+QuotedStr(Edit8.Text);
              if ComboBox4.Text='ABERTAS' then Where:=Where+' and VED_STATUS='+QuotedStr('A');
              if ComboBox4.Text='CANCELADAS' then Where:=Where+' and VED_STATUS='+QuotedStr('C');
              if ComboBox4.Text='FINALIZADAS' then Where:=Where+' and VED_STATUS='+QuotedStr('F');
              if ComboBox4.Text='INUTILIZADAS' then Where:=Where+' and VED_STATUS='+QuotedStr('I');
              FormVendasFast:=CriarFormVendasFast(DM);
              FormVendasFast.QY21.Close;
              FormVendasFast.QY21.SQL.Clear;
              FormVendasFast.QY21.SQL.Add(
                'select GRU_DESCRICAO, GRU_CODIGO, VEI_PRODUTO, VEI_DESCRICAO, CLI_NOME, CLI_CODIGO, sum(VEI_QUANTIDADE) as QTDE from VENDASITENS '+
                'left join VENDAS on VEI_VENDA=VED_CODIGO '+
                'left join CLIENTES on VED_CLIENTE=CLI_CODIGO '+
                'left join PRODUTOS on VEI_PRODUTO=PRO_CODIGO '+
                'left join GRUPOS on PRO_GRUPO=GRU_CODIGO '+
                'where VED_DTEMISSAO between :datainicial and :datafinal '+Where+' '+
                'group by GRU_DESCRICAO, GRU_CODIGO, VEI_PRODUTO, VEI_DESCRICAO, CLI_NOME, CLI_CODIGO '+
                'having sum(VEI_QUANTIDADE) >= :quantidade '+
                'order by GRU_DESCRICAO, VEI_DESCRICAO, 7 desc, CLI_NOME');
              FormVendasFast.QY21.ParamByName('datainicial').AsDate:=StrToDate(MaskEdit1.Text,FS);
              FormVendasFast.QY21.ParamByName('datafinal').AsDate:=StrToDate(MaskEdit2.Text,FS);
              FormVendasFast.QY21.ParamByName('quantidade').AsInteger:=StrToInt(Edit7.Text);
              FormVendasFast.QY21.Open;
              FormVendasFast.frxReport21.Variables['TITULO']:=QuotedStr('Melhores clientes por item vendido');
              FormVendasFast.frxReport21.Variables['USUARIO']:=QuotedStr(Apelido);
              FormVendasFast.frxReport21.Variables['HEADER1']:=QuotedStr(DM.TBEmpresaEMP_NOME.Value);
              FormVendasFast.frxReport21.Variables['HEADER2']:=QuotedStr(DM.TBEmpresaEMP_FONE1.Value+' - '+DM.TBEmpresaEMP_EMAIL.Value);
              FormVendasFast.frxReport21.Variables['HEADER3']:=QuotedStr(DM.TBEmpresaEMP_CNPJ.Value);
              FormVendasFast.frxReport21.Variables['DATAINICIAL']:=QuotedStr(MaskEdit1.Text);
              FormVendasFast.frxReport21.Variables['DATAFINAL']:=QuotedStr(MaskEdit2.Text);
              FormVendasFast.frxReport21.Variables['VED_STATUS']:=QuotedStr(ComboBox4.Text);
              FormVendasFast.frxReport21.Variables['GRU_CODIGO']:=QuotedStr(Edit5.Text);
              FormVendasFast.frxReport21.Variables['GRU_DESCRICAO']:=QuotedStr(Edit6.Text);
              FormVendasFast.frxReport21.Variables['PRO_CODIGO']:=QuotedStr(Edit8.Text);
              FormVendasFast.frxReport21.Variables['PRO_NOME']:=QuotedStr(Edit9.Text);
              FormVendasFast.frxReport21.Variables['QUANTIDADE']:=QuotedStr(Edit7.Text);
              PDF:=ExportarFast(DM,FormVendasFast.frxReport21,FormVendasFast);
              FormVendasFast.Free;
              FormVendasFast:=nil;
              {$ENDREGION}
            end;
        10: begin
              {$REGION 'Produtos vendidos por cliente'}
              if ComboBox5.Text='EMISSAO PEDIDO' then Where:='(VED_DTEMISSAO between :datainicial and :datafinal)' else
              if ComboBox5.Text='EMISSAO NOTA' then Where:='(NFE_DTEMISSAO between :datainicial and :datafinal)' else
              if ComboBox5.Text='DATA ENTREGA' then Where:='(VED_DTENTREGA between :datainicial and :datafinal)';
              if Edit2.Text<>'' then Where:=Where+' and VED_VENDEDOR='+QuotedStr(Edit1.Text);
              if Edit4.Text<>'' then Where:=Where+' and VED_CLIENTE='+QuotedStr(Edit3.Text);
              if Edit9.Text<>'' then Where:=Where+' and VEI_PRODUTO='+QuotedStr(Edit8.Text);
              if ComboBox4.Text='ABERTAS' then Where:=Where+' and VED_STATUS='+QuotedStr('A');
              if ComboBox4.Text='CANCELADAS' then Where:=Where+' and VED_STATUS='+QuotedStr('C');
              if ComboBox4.Text='FINALIZADAS' then Where:=Where+' and VED_STATUS='+QuotedStr('F');
              if ComboBox4.Text='INUTILIZADAS' then Where:=Where+' and VED_STATUS='+QuotedStr('I');
              FormVendasFast:=CriarFormVendasFast(DM);
              FormVendasFast.QY14.Close;
              FormVendasFast.QY14.SQL.Clear;
              FormVendasFast.QY14.SQL.Add(
                'select VEI_PRODUTO, VEI_DESCRICAO, VEI_PRODUTOREAL, VEI_CONVERSAO, sum(VEI_QUANTIDADE) as QTDE,'+
                'sum(VEI_QUANTIDADETROCA) as QTDETROCA, sum(VEI_VALORTOTAL) as TOTAL, VED_CLIENTE, CLI_NOME, PRO_NOME from VENDASITENS '+
                'left join VENDAS on VEI_VENDA=VED_CODIGO '+
                'left join CLIENTES on VED_CLIENTE=CLI_CODIGO '+
                'left join PRODUTOS on VEI_PRODUTOREAL=PRO_CODIGO '+
                'left join NFE on VED_NFE=NFE_CODIGO '+
                'where '+Where+' '+
                'group by CLI_NOME, VED_CLIENTE, VEI_PRODUTO, VEI_DESCRICAO, VEI_PRODUTOREAL, VEI_CONVERSAO, PRO_NOME '+
                'order by CLI_NOME, VEI_DESCRICAO');
              FormVendasFast.QY14.ParamByName('datainicial').AsDate:=StrToDate(MaskEdit1.Text,FS);
              FormVendasFast.QY14.ParamByName('datafinal').AsDate:=StrToDate(MaskEdit2.Text,FS);
              FormVendasFast.QY14.Open;
              FormVendasFast.frxReport14.Variables['TITULO']:=QuotedStr('Produtos vendidos por cliente');
              FormVendasFast.frxReport14.Variables['USUARIO']:=QuotedStr(Apelido);
              FormVendasFast.frxReport14.Variables['HEADER1']:=QuotedStr(DM.TBEmpresaEMP_NOME.Value);
              FormVendasFast.frxReport14.Variables['HEADER2']:=QuotedStr(DM.TBEmpresaEMP_FONE1.Value+' - '+DM.TBEmpresaEMP_EMAIL.Value);
              FormVendasFast.frxReport14.Variables['HEADER3']:=QuotedStr(DM.TBEmpresaEMP_CNPJ.Value);
              FormVendasFast.frxReport14.Variables['DATAINICIAL']:=QuotedStr(MaskEdit1.Text);
              FormVendasFast.frxReport14.Variables['DATAFINAL']:=QuotedStr(MaskEdit2.Text);
              FormVendasFast.frxReport14.Variables['DATA']:=QuotedStr(ComboBox5.Text);
              FormVendasFast.frxReport14.Variables['VED_STATUS']:=QuotedStr(ComboBox4.Text);
              FormVendasFast.frxReport14.Variables['CLI_CODIGO']:=QuotedStr(Edit3.Text);
              FormVendasFast.frxReport14.Variables['CLI_NOME']:=QuotedStr(Edit4.Text);
              FormVendasFast.frxReport14.Variables['PRO_CODIGO']:=QuotedStr(Edit8.Text);
              FormVendasFast.frxReport14.Variables['PRO_NOME']:=QuotedStr(Edit9.Text);
              FormVendasFast.frxReport14.Variables['VEN_CODIGO']:=QuotedStr(Edit1.Text);
              FormVendasFast.frxReport14.Variables['VEN_NOME']:=QuotedStr(Edit2.Text);
              PDF:=ExportarFast(DM,FormVendasFast.frxReport14,FormVendasFast);
              FormVendasFast.Free;
              FormVendasFast:=nil;
              {$ENDREGION}
            end;
        11: begin
              {$REGION 'Produtos vendidos por vendedor'}
              if ComboBox5.Text='EMISSAO PEDIDO' then Where:='(VED_DTEMISSAO between :datainicial and :datafinal)' else
              if ComboBox5.Text='EMISSAO NOTA' then Where:='(NFE_DTEMISSAO between :datainicial and :datafinal)' else
              if ComboBox5.Text='DATA ENTREGA' then Where:='(VED_DTENTREGA between :datainicial and :datafinal)';
              if Edit2.Text<>'' then Where:=Where+' and VED_VENDEDOR='+QuotedStr(Edit1.Text);
              if Edit4.Text<>'' then Where:=Where+' and VED_CLIENTE='+QuotedStr(Edit3.Text);
              if Edit9.Text<>'' then Where:=Where+' and VEI_PRODUTO='+QuotedStr(Edit8.Text);
              if ComboBox4.Text='ABERTAS' then Where:=Where+' and VED_STATUS='+QuotedStr('A');
              if ComboBox4.Text='CANCELADAS' then Where:=Where+' and VED_STATUS='+QuotedStr('C');
              if ComboBox4.Text='FINALIZADAS' then Where:=Where+' and VED_STATUS='+QuotedStr('F');
              if ComboBox4.Text='INUTILIZADAS' then Where:=Where+' and VED_STATUS='+QuotedStr('I');
              FormVendasFast:=CriarFormVendasFast(DM);
              FormVendasFast.QY15.Close;
              FormVendasFast.QY15.SQL.Clear;
              FormVendasFast.QY15.SQL.Add(
                'select VEI_PRODUTO, VEI_DESCRICAO, VEI_PRODUTOREAL, VEI_CONVERSAO, sum(VEI_QUANTIDADE) as QTDE,'+
                'sum(VEI_QUANTIDADETROCA) as QTDETROCA, sum(VEI_VALORTOTAL) as TOTAL, VED_VENDEDOR, VEN_NOME, PRO_NOME from VENDASITENS '+
                'left join VENDAS on VEI_VENDA=VED_CODIGO '+
                'left join VENDEDORES on VED_VENDEDOR=VEN_CODIGO '+
                'left join PRODUTOS on VEI_PRODUTOREAL=PRO_CODIGO '+
                'left join NFE on VED_NFE=NFE_CODIGO '+
                'where '+Where+' '+
                'group by VEN_NOME, VED_VENDEDOR, VEI_PRODUTO, VEI_DESCRICAO, VEI_PRODUTOREAL, VEI_CONVERSAO, PRO_NOME '+
                'order by VEN_NOME, VEI_DESCRICAO');
              FormVendasFast.QY15.ParamByName('datainicial').AsDate:=StrToDate(MaskEdit1.Text,FS);
              FormVendasFast.QY15.ParamByName('datafinal').AsDate:=StrToDate(MaskEdit2.Text,FS);
              FormVendasFast.QY15.Open;
              FormVendasFast.frxReport15.Variables['TITULO']:=QuotedStr('Produtos vendidos por cliente');
              FormVendasFast.frxReport15.Variables['USUARIO']:=QuotedStr(Apelido);
              FormVendasFast.frxReport15.Variables['HEADER1']:=QuotedStr(DM.TBEmpresaEMP_NOME.Value);
              FormVendasFast.frxReport15.Variables['HEADER2']:=QuotedStr(DM.TBEmpresaEMP_FONE1.Value+' - '+DM.TBEmpresaEMP_EMAIL.Value);
              FormVendasFast.frxReport15.Variables['HEADER3']:=QuotedStr(DM.TBEmpresaEMP_CNPJ.Value);
              FormVendasFast.frxReport15.Variables['DATAINICIAL']:=QuotedStr(MaskEdit1.Text);
              FormVendasFast.frxReport15.Variables['DATAFINAL']:=QuotedStr(MaskEdit2.Text);
              FormVendasFast.frxReport15.Variables['DATA']:=QuotedStr(ComboBox5.Text);
              FormVendasFast.frxReport15.Variables['VED_STATUS']:=QuotedStr(ComboBox4.Text);
              FormVendasFast.frxReport15.Variables['CLI_CODIGO']:=QuotedStr(Edit3.Text);
              FormVendasFast.frxReport15.Variables['CLI_NOME']:=QuotedStr(Edit4.Text);
              FormVendasFast.frxReport15.Variables['PRO_CODIGO']:=QuotedStr(Edit8.Text);
              FormVendasFast.frxReport15.Variables['PRO_NOME']:=QuotedStr(Edit9.Text);
              FormVendasFast.frxReport15.Variables['VEN_CODIGO']:=QuotedStr(Edit1.Text);
              FormVendasFast.frxReport15.Variables['VEN_NOME']:=QuotedStr(Edit2.Text);
              PDF:=ExportarFast(DM,FormVendasFast.frxReport15,FormVendasFast);
              FormVendasFast.Free;
              FormVendasFast:=nil;
              {$ENDREGION}
            end;
        12: begin
              {$REGION 'Protocolo de entrega a transportadora'}
              if ComboBox5.Text='EMISSAO PEDIDO' then Where:='(VED_DTEMISSAO between :datainicial and :datafinal)' else
              if ComboBox5.Text='EMISSAO NOTA' then Where:='(NFE_DTEMISSAO between :datainicial and :datafinal)' else
              if ComboBox5.Text='DATA ENTREGA' then Where:='(VED_DTENTREGA between :datainicial and :datafinal)';
              if Edit26.Text<>'' then Where:=Where+' and VED_TRANSPORTADORA='+QuotedStr(Edit25.Text);
              if ComboBox4.Text='ABERTAS' then Where:=Where+' and VED_STATUS='+QuotedStr('A');
              if ComboBox4.Text='CANCELADAS' then Where:=Where+' and VED_STATUS='+QuotedStr('C');
              if ComboBox4.Text='FINALIZADAS' then Where:=Where+' and VED_STATUS='+QuotedStr('F');
              if ComboBox4.Text='INUTILIZADAS' then Where:=Where+' and VED_STATUS='+QuotedStr('I');
              FormVendasFast:=CriarFormVendasFast(DM);
              FormVendasFast.QY34.Close;
              FormVendasFast.QY34.SQL.Clear;
              FormVendasFast.QY34.SQL.Add(
                'select VED_CLIENTE, VED_CODIGO, VED_DTEMISSAO, VED_ESPECIE, VED_NFE, VED_NOME, VED_STATUS, VED_TRANSPORTADORA, '+
                'VED_TRANSPNOME, VED_VALORTOTAL, VED_VOLUMES, VED_VOLUMESNUM, NFE_DTEMISSAO from VENDAS '+
                'left join NFE on VED_NFE=NFE_CODIGO '+
                'where '+Where+' '+
                'order by VED_TRANSPNOME, VED_NOME, VED_DTEMISSAO desc');
              FormVendasFast.QY34.ParamByName('datainicial').AsDate:=StrToDate(MaskEdit1.Text,FS);
              FormVendasFast.QY34.ParamByName('datafinal').AsDate:=StrToDate(MaskEdit2.Text,FS);
              FormVendasFast.QY34.Open;
              FormVendasFast.frxReport34.Variables['TITULO']:=QuotedStr('Protocolo de entrega a transportadora');
              FormVendasFast.frxReport34.Variables['USUARIO']:=QuotedStr(Apelido);
              FormVendasFast.frxReport34.Variables['HEADER1']:=QuotedStr(DM.TBEmpresaEMP_NOME.Value);
              FormVendasFast.frxReport34.Variables['HEADER2']:=QuotedStr(DM.TBEmpresaEMP_FONE1.Value+' - '+DM.TBEmpresaEMP_EMAIL.Value);
              FormVendasFast.frxReport34.Variables['HEADER3']:=QuotedStr(DM.TBEmpresaEMP_CNPJ.Value);
              FormVendasFast.frxReport34.Variables['DATA']:=QuotedStr(ComboBox5.Text);
              FormVendasFast.frxReport34.Variables['DATAINICIAL']:=QuotedStr(MaskEdit1.Text);
              FormVendasFast.frxReport34.Variables['DATAFINAL']:=QuotedStr(MaskEdit2.Text);
              FormVendasFast.frxReport34.Variables['VED_STATUS']:=QuotedStr(ComboBox4.Text);
              FormVendasFast.frxReport34.Variables['FOR_CODIGO']:=QuotedStr(Edit25.Text);
              FormVendasFast.frxReport34.Variables['FOR_NOME']:=QuotedStr(Edit26.Text);
              PDF:=ExportarFast(DM,FormVendasFast.frxReport34,FormVendasFast);
              FormVendasFast.Free;
              FormVendasFast:=nil;
              {$ENDREGION}
            end;
        13: begin
              {$REGION 'Rastreamento de lotes'}
              Where:=' and VEI_LOTE<>'+QuotedStr('');
              if Edit27.Text<>'' then Where:=' and VEI_LOTE='+QuotedStr(Edit10.Text);
              if Edit4.Text<>'' then Where:=Where+' and VED_CLIENTE='+QuotedStr(Edit3.Text);
              if Edit2.Text<>'' then Where:=Where+' and VED_VENDEDOR='+QuotedStr(Edit1.Text);
              if ComboBox4.Text='ABERTAS' then Where:=Where+' and VED_STATUS='+QuotedStr('A');
              if ComboBox4.Text='CANCELADAS' then Where:=Where+' and VED_STATUS='+QuotedStr('C');
              if ComboBox4.Text='FINALIZADAS' then Where:=Where+' and VED_STATUS='+QuotedStr('F');
              if ComboBox4.Text='INUTILIZADAS' then Where:=Where+' and VED_STATUS='+QuotedStr('I');
              FormVendasFast:=CriarFormVendasFast(DM);
              FormVendasFast.QY22.Close;
              FormVendasFast.QY22.SQL.Clear;
              FormVendasFast.QY22.SQL.Add(
                'select VEI_DESCRICAO, VEI_LOTE, VEI_PRODUTO, VEI_QUANTIDADE, VEI_VENDA, VED_CLIENTE, '+
                'VED_DTEMISSAO, VED_NOME, VED_STATUS, LOT_CODIGO, LOT_FABRICACAO, LOT_LOTE, LOT_QUANTIDADE, LOT_VALIDADE from VENDASITENS '+
                'left join VENDAS on VEI_VENDA=VED_CODIGO '+
                'left join LOTES on VEI_LOTE=LOT_CODIGO '+
                'where VED_DTEMISSAO between :datainicial and :datafinal '+Where+' '+
                'order by VEI_LOTE, VEI_PRODUTO, VED_NOME');
              FormVendasFast.QY22.ParamByName('datainicial').AsDate:=StrToDate(MaskEdit1.Text,FS);
              FormVendasFast.QY22.ParamByName('datafinal').AsDate:=StrToDate(MaskEdit2.Text,FS);
              FormVendasFast.QY22.Open;
              FormVendasFast.frxReport22.Variables['TITULO']:=QuotedStr('Rastreamento de lotes');
              FormVendasFast.frxReport22.Variables['USUARIO']:=QuotedStr(Apelido);
              FormVendasFast.frxReport22.Variables['HEADER1']:=QuotedStr(DM.TBEmpresaEMP_NOME.Value);
              FormVendasFast.frxReport22.Variables['HEADER2']:=QuotedStr(DM.TBEmpresaEMP_FONE1.Value+' - '+DM.TBEmpresaEMP_EMAIL.Value);
              FormVendasFast.frxReport22.Variables['HEADER3']:=QuotedStr(DM.TBEmpresaEMP_CNPJ.Value);
              FormVendasFast.frxReport22.Variables['DATAINICIAL']:=QuotedStr(MaskEdit1.Text);
              FormVendasFast.frxReport22.Variables['DATAFINAL']:=QuotedStr(MaskEdit2.Text);
              FormVendasFast.frxReport22.Variables['VED_STATUS']:=QuotedStr(ComboBox4.Text);
              FormVendasFast.frxReport22.Variables['CLI_CODIGO']:=QuotedStr(Edit3.Text);
              FormVendasFast.frxReport22.Variables['CLI_NOME']:=QuotedStr(Edit4.Text);
              FormVendasFast.frxReport22.Variables['VEN_CODIGO']:=QuotedStr(Edit1.Text);
              FormVendasFast.frxReport22.Variables['VEN_NOME']:=QuotedStr(Edit2.Text);
              FormVendasFast.frxReport22.Variables['LOT_CODIGO']:=QuotedStr(Edit10.Text);
              FormVendasFast.frxReport22.Variables['LOT_LOTE']:=QuotedStr(Edit27.Text);
              PDF:=ExportarFast(DM,FormVendasFast.frxReport22,FormVendasFast);
              FormVendasFast.Free;
              FormVendasFast:=nil;
              {$ENDREGION}
            end;
        14: begin
              {$REGION 'Trocas por vendedor'}
              if ComboBox5.Text='EMISSAO PEDIDO' then Where:=' and (VED_DTEMISSAO between :datainicial and :datafinal)' else
              if ComboBox5.Text='EMISSAO NOTA' then Where:=' and (NFE_DTEMISSAO between :datainicial and :datafinal)' else
              if ComboBox5.Text='DATA ENTREGA' then Where:=Where+' VED_DTENTREGA between :datainicial and :datafinal';
              if Edit2.Text<>'' then Where:=Where+' and VED_VENDEDOR='+QuotedStr(Edit1.Text);
              if Edit4.Text<>'' then Where:=Where+' and VED_CLIENTE='+QuotedStr(Edit3.Text);
              if ComboBox4.Text='ABERTAS' then Where:=Where+' and VED_STATUS='+QuotedStr('A');
              if ComboBox4.Text='CANCELADAS' then Where:=Where+' and VED_STATUS='+QuotedStr('C');
              if ComboBox4.Text='FINALIZADAS' then Where:=Where+' and VED_STATUS='+QuotedStr('F');
              if ComboBox4.Text='INUTILIZADAS' then Where:=Where+' and VED_STATUS='+QuotedStr('I');
              FormVendasFast:=CriarFormVendasFast(DM);
              FormVendasFast.QY17.Close;
              FormVendasFast.QY17.SQL.Clear;
              FormVendasFast.QY17.SQL.Add(
                'select VEI_PRODUTO, VEI_DESCRICAO, VEI_PRODUTOREAL, VEI_CONVERSAO, sum(VEI_QUANTIDADE) as QTDE, '+
                'sum(VEI_QUANTIDADETROCA) as QTDETROCA, sum(VEI_VALORTOTAL) as TOTAL, sum(VEI_DESCVALOR) as TOTALDESC, '+
                'VED_VENDEDOR, VEN_NOME, PRO_NOME from VENDASITENS '+
                'left join VENDAS on VEI_VENDA=VED_CODIGO '+
                'left join VENDEDORES on VED_VENDEDOR=VEN_CODIGO '+
                'left join PRODUTOS on VEI_PRODUTOREAL=PRO_CODIGO '+
                'left join NFE on VED_NFE=NFE_CODIGO '+
                'where VEI_QUANTIDADETROCA>0 '+Where+' '+
                'group by VEN_NOME, VED_VENDEDOR, VEI_PRODUTO, VEI_DESCRICAO, VEI_PRODUTOREAL, VEI_CONVERSAO, PRO_NOME '+
                'order by VEN_NOME, VEI_DESCRICAO');
              FormVendasFast.QY17.ParamByName('datainicial').AsDate:=StrToDate(MaskEdit1.Text,FS);
              FormVendasFast.QY17.ParamByName('datafinal').AsDate:=StrToDate(MaskEdit2.Text,FS);
              FormVendasFast.QY17.Open;
              FormVendasFast.frxReport17.Variables['TITULO']:=QuotedStr('Trocas realizadas por vendedor');
              FormVendasFast.frxReport17.Variables['USUARIO']:=QuotedStr(Apelido);
              FormVendasFast.frxReport17.Variables['HEADER1']:=QuotedStr(DM.TBEmpresaEMP_NOME.Value);
              FormVendasFast.frxReport17.Variables['HEADER2']:=QuotedStr(DM.TBEmpresaEMP_FONE1.Value+' - '+DM.TBEmpresaEMP_EMAIL.Value);
              FormVendasFast.frxReport17.Variables['HEADER3']:=QuotedStr(DM.TBEmpresaEMP_CNPJ.Value);
              FormVendasFast.frxReport17.Variables['DATAINICIAL']:=QuotedStr(MaskEdit1.Text);
              FormVendasFast.frxReport17.Variables['DATAFINAL']:=QuotedStr(MaskEdit2.Text);
              FormVendasFast.frxReport17.Variables['DATA']:=QuotedStr(ComboBox5.Text);
              FormVendasFast.frxReport17.Variables['VED_STATUS']:=QuotedStr(ComboBox4.Text);
              FormVendasFast.frxReport17.Variables['CLI_CODIGO']:=QuotedStr(Edit3.Text);
              FormVendasFast.frxReport17.Variables['CLI_NOME']:=QuotedStr(Edit4.Text);
              FormVendasFast.frxReport17.Variables['VEN_CODIGO']:=QuotedStr(Edit1.Text);
              FormVendasFast.frxReport17.Variables['VEN_NOME']:=QuotedStr(Edit2.Text);
              PDF:=ExportarFast(DM,FormVendasFast.frxReport17,FormVendasFast);
              FormVendasFast.Free;
              FormVendasFast:=nil;
              {$ENDREGION}
            end;
        15: begin
              {$REGION 'Vendas por classificação fiscal'}
              if Edit2.Text<>'' then Where:=Where+' and VED_VENDEDOR='+QuotedStr(Edit1.Text);
              if Edit30.Text<>'' then Where:=Where+' and VEI_CLASSFISCAL='+QuotedStr(Edit28.Text)+' and coalesce(VEI_EXCECAO,0)='+QuotedStr(Edit29.Text);
              if ComboBox4.Text='ABERTAS' then Where:=Where+' and VED_STATUS='+QuotedStr('A');
              if ComboBox4.Text='CANCELADAS' then Where:=Where+' and VED_STATUS='+QuotedStr('C');
              if ComboBox4.Text='FINALIZADAS' then Where:=Where+' and VED_STATUS='+QuotedStr('F');
              if ComboBox4.Text='INUTILIZADAS' then Where:=Where+' and VED_STATUS='+QuotedStr('I');
              FormVendasFast:=CriarFormVendasFast(DM);
              FormVendasFast.QY35.Close;
              FormVendasFast.QY35.SQL.Clear;
              FormVendasFast.QY35.SQL.Add(
                'select VEI_CLASSFISCAL||''-''||coalesce(VEI_EXCECAO,0) as VEI_CLASSFISCAL, VEI_DESCRICAO, coalesce(VEI_EXCECAO,0) as VEI_EXCECAO, '+
                'VEI_PRECOCUSTO, VEI_PRODUTO, VEI_QUANTIDADE, VEI_VALORTOTAL, VEI_VALORUNIT, VED_CODIGO, VED_DTEMISSAO, '+
                'VED_NFE, VED_STATUS, VED_VALORTOTAL, CLF_DESCRICAO from VENDASITENS '+
                'left join VENDAS on VEI_VENDA=VED_CODIGO '+
                'left join CLASSFISCAL on VEI_CLASSFISCAL=CLF_CODIGO and coalesce(VEI_EXCECAO,0)=CLF_EXCECAO '+
                'where VED_DTEMISSAO between :datainicial and :datafinal '+Where+' '+
                'order by 1, VED_DTEMISSAO');
              FormVendasFast.QY35.ParamByName('datainicial').AsDate:=StrToDate(MaskEdit1.Text,FS);
              FormVendasFast.QY35.ParamByName('datafinal').AsDate:=StrToDate(MaskEdit2.Text,FS);
              FormVendasFast.QY35.Open;
              FormVendasFast.frxReport35.Variables['TITULO']:=QuotedStr('Vendas por classificação fiscal');
              FormVendasFast.frxReport35.Variables['USUARIO']:=QuotedStr(Apelido);
              FormVendasFast.frxReport35.Variables['HEADER1']:=QuotedStr(DM.TBEmpresaEMP_NOME.Value);
              FormVendasFast.frxReport35.Variables['HEADER2']:=QuotedStr(DM.TBEmpresaEMP_FONE1.Value+' - '+DM.TBEmpresaEMP_EMAIL.Value);
              FormVendasFast.frxReport35.Variables['HEADER3']:=QuotedStr(DM.TBEmpresaEMP_CNPJ.Value);
              FormVendasFast.frxReport35.Variables['DATAINICIAL']:=QuotedStr(MaskEdit1.Text);
              FormVendasFast.frxReport35.Variables['DATAFINAL']:=QuotedStr(MaskEdit2.Text);
              FormVendasFast.frxReport35.Variables['VED_STATUS']:=QuotedStr(ComboBox4.Text);
              FormVendasFast.frxReport35.Variables['CLF_CODIGO']:=QuotedStr(Edit28.Text);
              FormVendasFast.frxReport35.Variables['CLF_EXCECAO']:=QuotedStr(Edit29.Text);
              FormVendasFast.frxReport35.Variables['CLF_DESCRICAO']:=QuotedStr(Edit30.Text);
              FormVendasFast.frxReport35.Variables['VEN_CODIGO']:=QuotedStr(Edit1.Text);
              FormVendasFast.frxReport35.Variables['VEN_NOME']:=QuotedStr(Edit2.Text);
              PDF:=ExportarFast(DM,FormVendasFast.frxReport35,FormVendasFast);
              FormVendasFast.Free;
              FormVendasFast:=nil;
              {$ENDREGION}
            end;
        16: begin
              {$REGION 'Vendas por cliente'}
              if Edit4.Text<>'' then Where:=Where+' and VED_CLIENTE='+QuotedStr(Edit3.Text);
              if Edit2.Text<>'' then Where:=Where+' and VED_VENDEDOR='+QuotedStr(Edit1.Text);
              if ComboBox4.Text='ABERTAS' then Where:=Where+' and VED_STATUS='+QuotedStr('A');
              if ComboBox4.Text='CANCELADAS' then Where:=Where+' and VED_STATUS='+QuotedStr('C');
              if ComboBox4.Text='FINALIZADAS' then Where:=Where+' and VED_STATUS='+QuotedStr('F');
              if ComboBox4.Text='INUTILIZADAS' then Where:=Where+' and VED_STATUS='+QuotedStr('I');
              if ComboBox6.Text='SIM - ABERTOS' then Where:=Where+' and (VED_VIAINTERNET='+QuotedStr('S')+' and VED_VIAINTERNETSTATUS='+QuotedStr('A')+')';
              if ComboBox6.Text='SIM - FINALIZADOS' then Where:=Where+' and (VED_VIAINTERNET='+QuotedStr('S')+' and VED_VIAINTERNETSTATUS='+QuotedStr('F')+')';
              if ComboBox6.Text='NAO' then Where:=Where+' and VED_VIAINTERNET='+QuotedStr('N');
              if ComboBox7.Text='SIM' then Where:=Where+' and VED_ENTREGUE='+QuotedStr('S');
              if ComboBox7.Text='NAO' then Where:=Where+' and VED_ENTREGUE='+QuotedStr('N');
              FormVendasFast:=CriarFormVendasFast(DM);
              FormVendasFast.QY01.Close;
              FormVendasFast.QY01.SQL.Clear;
              FormVendasFast.QY01.SQL.Add(
                'select VED_CODIGO, VED_CLIENTE, VED_DESCVALOR, VED_DTEMISSAO, VED_NFE, VED_STATUS, VED_TOTALSERVICOS, '+
                'VED_TOTALPRODUTOS, VED_TOTALITENS, VED_VALORTOTAL, VED_VIAINTERNET, VED_VIAINTERNETSTATUS, VED_VENDEDOR, CLI_NOME from VENDAS '+
                'left join CLIENTES on VED_CLIENTE=CLI_CODIGO '+
                'where VED_DTEMISSAO between :datainicial and :datafinal '+Where+' '+
                'order by CLI_NOME, VED_DTEMISSAO, VED_CODIGO desc');
              FormVendasFast.QY01.ParamByName('datainicial').AsDate:=StrToDate(MaskEdit1.Text,FS);
              FormVendasFast.QY01.ParamByName('datafinal').AsDate:=StrToDate(MaskEdit2.Text,FS);
              FormVendasFast.QY01.Open;
              FormVendasFast.frxReport1.Variables['TITULO']:=QuotedStr('Vendas por cliente');
              FormVendasFast.frxReport1.Variables['USUARIO']:=QuotedStr(Apelido);
              FormVendasFast.frxReport1.Variables['HEADER1']:=QuotedStr(DM.TBEmpresaEMP_NOME.Value);
              FormVendasFast.frxReport1.Variables['HEADER2']:=QuotedStr(DM.TBEmpresaEMP_FONE1.Value+' - '+DM.TBEmpresaEMP_EMAIL.Value);
              FormVendasFast.frxReport1.Variables['HEADER3']:=QuotedStr(DM.TBEmpresaEMP_CNPJ.Value);
              FormVendasFast.frxReport1.Variables['DATAINICIAL']:=QuotedStr(MaskEdit1.Text);
              FormVendasFast.frxReport1.Variables['DATAFINAL']:=QuotedStr(MaskEdit2.Text);
              FormVendasFast.frxReport1.Variables['VED_ENTREGUE']:=QuotedStr(ComboBox7.Text);
              FormVendasFast.frxReport1.Variables['VED_STATUS']:=QuotedStr(ComboBox4.Text);
              FormVendasFast.frxReport1.Variables['VED_VIAINTERNET']:=QuotedStr(ComboBox6.Text);
              FormVendasFast.frxReport1.Variables['CLI_CODIGO']:=QuotedStr(Edit3.Text);
              FormVendasFast.frxReport1.Variables['CLI_NOME']:=QuotedStr(Edit4.Text);
              FormVendasFast.frxReport1.Variables['VEN_CODIGO']:=QuotedStr(Edit1.Text);
              FormVendasFast.frxReport1.Variables['VEN_NOME']:=QuotedStr(Edit2.Text);
              PDF:=ExportarFast(DM,FormVendasFast.frxReport1,FormVendasFast);
              FormVendasFast.Free;
              FormVendasFast:=nil;
              {$ENDREGION}
            end;
        17: begin
              {$REGION 'Vendas por cliente com itens'}
              if Edit4.Text<>'' then Where:=Where+' and VED_CLIENTE='+QuotedStr(Edit3.Text);
              if Edit2.Text<>'' then Where:=Where+' and VED_VENDEDOR='+QuotedStr(Edit1.Text);
              if ComboBox4.Text='ABERTAS' then Where:=Where+' and VED_STATUS='+QuotedStr('A');
              if ComboBox4.Text='CANCELADAS' then Where:=Where+' and VED_STATUS='+QuotedStr('C');
              if ComboBox4.Text='FINALIZADAS' then Where:=Where+' and VED_STATUS='+QuotedStr('F');
              if ComboBox4.Text='INUTILIZADAS' then Where:=Where+' and VED_STATUS='+QuotedStr('I');
              if ComboBox6.Text='SIM - ABERTOS' then Where:=Where+' and (VED_VIAINTERNET='+QuotedStr('S')+' and VED_VIAINTERNETSTATUS='+QuotedStr('A')+')';
              if ComboBox6.Text='SIM - FINALIZADOS' then Where:=Where+' and (VED_VIAINTERNET='+QuotedStr('S')+' and VED_VIAINTERNETSTATUS='+QuotedStr('F')+')';
              if ComboBox6.Text='NAO' then Where:=Where+' and VED_VIAINTERNET='+QuotedStr('N');
              if ComboBox7.Text='SIM' then Where:=Where+' and VED_ENTREGUE='+QuotedStr('S');
              if ComboBox7.Text='NAO' then Where:=Where+' and VED_ENTREGUE='+QuotedStr('N');
              FormVendasFast:=CriarFormVendasFast(DM);
              FormVendasFast.QY02.Close;
              FormVendasFast.QY02.SQL.Clear;
              FormVendasFast.QY02.SQL.Add(
                'select VED_CODIGO, VED_CLIENTE, VED_DESCVALOR, VED_DTEMISSAO, VED_NFE, VED_STATUS, VED_TOTALSERVICOS, '+
                'VED_TOTALPRODUTOS, VED_TOTALITENS, VED_VALORTOTAL, VED_VIAINTERNET, VED_VIAINTERNETSTATUS, VED_VENDEDOR, CLI_NOME from VENDAS '+
                'left join CLIENTES on VED_CLIENTE=CLI_CODIGO '+
                'where VED_DTEMISSAO between :datainicial and :datafinal '+Where+' '+
                'order by CLI_NOME, VED_DTEMISSAO, VED_CODIGO desc');
              FormVendasFast.QY02.ParamByName('datainicial').AsDate:=StrToDate(MaskEdit1.Text,FS);
              FormVendasFast.QY02.ParamByName('datafinal').AsDate:=StrToDate(MaskEdit2.Text,FS);
              FormVendasFast.QY02.Open;
              FormVendasFast.QY02a.Open;
              FormVendasFast.frxReport2.Variables['TITULO']:=QuotedStr('Vendas por cliente com itens');
              FormVendasFast.frxReport2.Variables['USUARIO']:=QuotedStr(Apelido);
              FormVendasFast.frxReport2.Variables['HEADER1']:=QuotedStr(DM.TBEmpresaEMP_NOME.Value);
              FormVendasFast.frxReport2.Variables['HEADER2']:=QuotedStr(DM.TBEmpresaEMP_FONE1.Value+' - '+DM.TBEmpresaEMP_EMAIL.Value);
              FormVendasFast.frxReport2.Variables['HEADER3']:=QuotedStr(DM.TBEmpresaEMP_CNPJ.Value);
              FormVendasFast.frxReport2.Variables['DATAINICIAL']:=QuotedStr(MaskEdit1.Text);
              FormVendasFast.frxReport2.Variables['DATAFINAL']:=QuotedStr(MaskEdit2.Text);
              FormVendasFast.frxReport2.Variables['VED_ENTREGUE']:=QuotedStr(ComboBox7.Text);
              FormVendasFast.frxReport2.Variables['VED_STATUS']:=QuotedStr(ComboBox4.Text);
              FormVendasFast.frxReport2.Variables['VED_VIAINTERNET']:=QuotedStr(ComboBox6.Text);
              FormVendasFast.frxReport2.Variables['CLI_CODIGO']:=QuotedStr(Edit3.Text);
              FormVendasFast.frxReport2.Variables['CLI_NOME']:=QuotedStr(Edit4.Text);
              FormVendasFast.frxReport2.Variables['VEN_CODIGO']:=QuotedStr(Edit1.Text);
              FormVendasFast.frxReport2.Variables['VEN_NOME']:=QuotedStr(Edit2.Text);
              PDF:=ExportarFast(DM,FormVendasFast.frxReport2,FormVendasFast);
              FormVendasFast.Free;
              FormVendasFast:=nil;
              {$ENDREGION}
            end;
        18: begin
              {$REGION 'Vendas por condição de pagamento analítico'}
              if Edit14.Text<>'' then Where:=Where+' and VED_CONDICAO='+QuotedStr(Edit13.Text);
              if Edit4.Text<>'' then Where:=Where+' and VED_CLIENTE='+QuotedStr(Edit3.Text);
              if Edit2.Text<>'' then Where:=Where+' and VED_VENDEDOR='+QuotedStr(Edit1.Text);
              if ComboBox4.Text='ABERTAS' then Where:=Where+' and VED_STATUS='+QuotedStr('A');
              if ComboBox4.Text='CANCELADAS' then Where:=Where+' and VED_STATUS='+QuotedStr('C');
              if ComboBox4.Text='FINALIZADAS' then Where:=Where+' and VED_STATUS='+QuotedStr('F');
              if ComboBox4.Text='INUTILIZADAS' then Where:=Where+' and VED_STATUS='+QuotedStr('I');
              if ComboBox6.Text='SIM - ABERTOS' then Where:=Where+' and (VED_VIAINTERNET='+QuotedStr('S')+' and VED_VIAINTERNETSTATUS='+QuotedStr('A')+')';
              if ComboBox6.Text='SIM - FINALIZADOS' then Where:=Where+' and (VED_VIAINTERNET='+QuotedStr('S')+' and VED_VIAINTERNETSTATUS='+QuotedStr('F')+')';
              if ComboBox6.Text='NAO' then Where:=Where+' and VED_VIAINTERNET='+QuotedStr('N');
              if ComboBox7.Text='SIM' then Where:=Where+' and VED_ENTREGUE='+QuotedStr('S');
              if ComboBox7.Text='NAO' then Where:=Where+' and VED_ENTREGUE='+QuotedStr('N');
              FormVendasFast:=CriarFormVendasFast(DM);
              FormVendasFast.QY10.Close;
              FormVendasFast.QY10.SQL.Clear;
              FormVendasFast.QY10.SQL.Add(
                'select VED_CLIENTE, VED_CODIGO, VED_CONDICAO, VED_DTEMISSAO, VED_NOME, VED_VALORTOTAL, VED_VENDEDOR, CPG_DESCRICAO, VEN_NOME from VENDAS '+
                'left join CONDICOES on VED_CONDICAO=CPG_CODIGO '+
                'left join VENDEDORES on VED_VENDEDOR=VEN_CODIGO '+
                'where VED_DTEMISSAO between :datainicial and :datafinal '+Where+' '+
                'order by CPG_DESCRICAO, VED_DTEMISSAO, VED_NOME');
              FormVendasFast.QY10.ParamByName('datainicial').AsDate:=StrToDate(MaskEdit1.Text,FS);
              FormVendasFast.QY10.ParamByName('datafinal').AsDate:=StrToDate(MaskEdit2.Text,FS);
              FormVendasFast.QY10.Open;
              FormVendasFast.frxReport10.Variables['TITULO']:=QuotedStr('Vendas por condição de pagamento sintético');
              FormVendasFast.frxReport10.Variables['USUARIO']:=QuotedStr(Apelido);
              FormVendasFast.frxReport10.Variables['HEADER1']:=QuotedStr(DM.TBEmpresaEMP_NOME.Value);
              FormVendasFast.frxReport10.Variables['HEADER2']:=QuotedStr(DM.TBEmpresaEMP_FONE1.Value+' - '+DM.TBEmpresaEMP_EMAIL.Value);
              FormVendasFast.frxReport10.Variables['HEADER3']:=QuotedStr(DM.TBEmpresaEMP_CNPJ.Value);
              FormVendasFast.frxReport10.Variables['DATAINICIAL']:=QuotedStr(MaskEdit1.Text);
              FormVendasFast.frxReport10.Variables['DATAFINAL']:=QuotedStr(MaskEdit2.Text);
              FormVendasFast.frxReport10.Variables['VED_ENTREGUE']:=QuotedStr(ComboBox7.Text);
              FormVendasFast.frxReport10.Variables['VED_STATUS']:=QuotedStr(ComboBox4.Text);
              FormVendasFast.frxReport10.Variables['VED_VIAINTERNET']:=QuotedStr(ComboBox6.Text);
              FormVendasFast.frxReport10.Variables['CPG_CODIGO']:=QuotedStr(Edit13.Text);
              FormVendasFast.frxReport10.Variables['CPG_DESCRICAO']:=QuotedStr(Edit14.Text);
              FormVendasFast.frxReport10.Variables['VEN_CODIGO']:=QuotedStr(Edit1.Text);
              FormVendasFast.frxReport10.Variables['VEN_NOME']:=QuotedStr(Edit2.Text);
              PDF:=ExportarFast(DM,FormVendasFast.frxReport10,FormVendasFast);
              FormVendasFast.Free;
              FormVendasFast:=nil;
              {$ENDREGION}
            end;
        19: begin
              {$REGION 'Vendas por condição de pagamento sintético'}
              if Edit14.Text<>'' then Where:=Where+' and VED_CONDICAO='+QuotedStr(Edit13.Text);
              if Edit4.Text<>'' then Where:=Where+' and VED_CLIENTE='+QuotedStr(Edit3.Text);
              if Edit2.Text<>'' then Where:=Where+' and VED_VENDEDOR='+QuotedStr(Edit1.Text);
              if ComboBox4.Text='ABERTAS' then Where:=Where+' and VED_STATUS='+QuotedStr('A');
              if ComboBox4.Text='CANCELADAS' then Where:=Where+' and VED_STATUS='+QuotedStr('C');
              if ComboBox4.Text='FINALIZADAS' then Where:=Where+' and VED_STATUS='+QuotedStr('F');
              if ComboBox4.Text='INUTILIZADAS' then Where:=Where+' and VED_STATUS='+QuotedStr('I');
              if ComboBox6.Text='SIM - ABERTOS' then Where:=Where+' and (VED_VIAINTERNET='+QuotedStr('S')+' and VED_VIAINTERNETSTATUS='+QuotedStr('A')+')';
              if ComboBox6.Text='SIM - FINALIZADOS' then Where:=Where+' and (VED_VIAINTERNET='+QuotedStr('S')+' and VED_VIAINTERNETSTATUS='+QuotedStr('F')+')';
              if ComboBox6.Text='NAO' then Where:=Where+' and VED_VIAINTERNET='+QuotedStr('N');
              if ComboBox7.Text='SIM' then Where:=Where+' and VED_ENTREGUE='+QuotedStr('S');
              if ComboBox7.Text='NAO' then Where:=Where+' and VED_ENTREGUE='+QuotedStr('N');
              FormVendasFast:=CriarFormVendasFast(DM);
              FormVendasFast.QY09.Close;
              FormVendasFast.QY09.SQL.Clear;
              FormVendasFast.QY09.SQL.Add(
                'select sum(VED_VALORTOTAL) as TOTAL, VED_CONDICAO, VED_VENDEDOR, CPG_DESCRICAO, VEN_NOME from VENDAS '+
                'left join CONDICOES on VED_CONDICAO=CPG_CODIGO '+
                'left join VENDEDORES on VED_VENDEDOR=VEN_CODIGO '+
                'where VED_DTEMISSAO between :datainicial and :datafinal '+Where+' '+
                'group by VED_CONDICAO, CPG_DESCRICAO, VED_VENDEDOR, VEN_NOME '+
                'order by CPG_DESCRICAO, VEN_NOME');
              FormVendasFast.QY09.ParamByName('datainicial').AsDate:=StrToDate(MaskEdit1.Text,FS);
              FormVendasFast.QY09.ParamByName('datafinal').AsDate:=StrToDate(MaskEdit2.Text,FS);
              FormVendasFast.QY09.Open;
              FormVendasFast.frxReport9.Variables['TITULO']:=QuotedStr('Vendas por condição de pagamento sintético');
              FormVendasFast.frxReport9.Variables['USUARIO']:=QuotedStr(Apelido);
              FormVendasFast.frxReport9.Variables['HEADER1']:=QuotedStr(DM.TBEmpresaEMP_NOME.Value);
              FormVendasFast.frxReport9.Variables['HEADER2']:=QuotedStr(DM.TBEmpresaEMP_FONE1.Value+' - '+DM.TBEmpresaEMP_EMAIL.Value);
              FormVendasFast.frxReport9.Variables['HEADER3']:=QuotedStr(DM.TBEmpresaEMP_CNPJ.Value);
              FormVendasFast.frxReport9.Variables['DATAINICIAL']:=QuotedStr(MaskEdit1.Text);
              FormVendasFast.frxReport9.Variables['DATAFINAL']:=QuotedStr(MaskEdit2.Text);
              FormVendasFast.frxReport9.Variables['VED_ENTREGUE']:=QuotedStr(ComboBox7.Text);
              FormVendasFast.frxReport9.Variables['VED_STATUS']:=QuotedStr(ComboBox4.Text);
              FormVendasFast.frxReport9.Variables['VED_VIAINTERNET']:=QuotedStr(ComboBox6.Text);
              FormVendasFast.frxReport9.Variables['CPG_CODIGO']:=QuotedStr(Edit13.Text);
              FormVendasFast.frxReport9.Variables['CPG_DESCRICAO']:=QuotedStr(Edit14.Text);
              FormVendasFast.frxReport9.Variables['VEN_CODIGO']:=QuotedStr(Edit1.Text);
              FormVendasFast.frxReport9.Variables['VEN_NOME']:=QuotedStr(Edit2.Text);
              PDF:=ExportarFast(DM,FormVendasFast.frxReport9,FormVendasFast);
              FormVendasFast.Free;
              FormVendasFast:=nil;
              {$ENDREGION}
            end;
        20: begin
              {$REGION 'Vendas por família'}
              if Edit4.Text<>'' then Where:=Where+' and VED_CLIENTE='+QuotedStr(Edit3.Text);
              if Edit2.Text<>'' then Where:=Where+' and VED_VENDEDOR='+QuotedStr(Edit1.Text);
              if Edit16.Text<>'' then Where:=Where+' and PRO_FAMILIA='+QuotedStr(Edit15.Text);
              if Edit9.Text<>'' then Where:=Where+' and VEI_PRODUTO='+QuotedStr(Edit8.Text);
              if ComboBox4.Text='ABERTAS' then Where:=Where+' and VED_STATUS='+QuotedStr('A');
              if ComboBox4.Text='CANCELADAS' then Where:=Where+' and VED_STATUS='+QuotedStr('C');
              if ComboBox4.Text='FINALIZADAS' then Where:=Where+' and VED_STATUS='+QuotedStr('F');
              if ComboBox4.Text='INUTILIZADAS' then Where:=Where+' and VED_STATUS='+QuotedStr('I');
              if ComboBox6.Text='SIM - ABERTOS' then Where:=Where+' and (VED_VIAINTERNET='+QuotedStr('S')+' and VED_VIAINTERNETSTATUS='+QuotedStr('A')+')';
              if ComboBox6.Text='SIM - FINALIZADOS' then Where:=Where+' and (VED_VIAINTERNET='+QuotedStr('S')+' and VED_VIAINTERNETSTATUS='+QuotedStr('F')+')';
              if ComboBox6.Text='NAO' then Where:=Where+' and VED_VIAINTERNET='+QuotedStr('N');
              if ComboBox7.Text='SIM' then Where:=Where+' and VED_ENTREGUE='+QuotedStr('S');
              if ComboBox7.Text='NAO' then Where:=Where+' and VED_ENTREGUE='+QuotedStr('N');
              if ComboBox8.Text='ENTRADA' then Where:=Where+' and VED_ENTRADASAIDA='+QuotedStr('E');
              if ComboBox8.Text='SAIDA' then Where:=Where+' and VED_ENTRADASAIDA='+QuotedStr('S');
              if ComboBox9.Text='SIM' then Where:=Where+' and NAT_DEVOLUCAO='+QuotedStr('S');
              if ComboBox9.Text='NAO' then Where:=Where+' and NAT_DEVOLUCAO='+QuotedStr('N');

              FormVendasFast:=CriarFormVendasFast(DM);
              FormVendasFast.QY06.Close;
              FormVendasFast.QY06.SQL.Clear;
              FormVendasFast.QY06.SQL.Add(
                'select VEI_DESCRICAO, VEI_DESCVALOR, VEI_PRODUTO, VEI_QUANTIDADE, VEI_VALORTOTAL, VEI_VALORUNIT, VEI_VENDA, '+
                'VED_NOME, VED_CLIENTE, VED_VENDEDOR, VED_DTEMISSAO, PRO_FAMILIA, FAM_DESCRICAO from VENDASITENS '+
                'left join VENDAS on VEI_VENDA=VED_CODIGO '+
                'left join PRODUTOS on VEI_PRODUTO=PRO_CODIGO '+
                'left join FAMILIAS on PRO_FAMILIA=FAM_CODIGO '+
                'left join NATUREZAS on VED_CFOP=NAT_CODIGO '+
                'where VED_DTEMISSAO between :datainicial and :datafinal '+Where+' '+
                'order by FAM_DESCRICAO, VEI_DESCRICAO, VED_NOME, VED_CODIGO desc');
              FormVendasFast.QY06.ParamByName('datainicial').AsDate:=StrToDate(MaskEdit1.Text,FS);
              FormVendasFast.QY06.ParamByName('datafinal').AsDate:=StrToDate(MaskEdit2.Text,FS);
              FormVendasFast.QY06.Open;
              FormVendasFast.frxReport6.Variables['TITULO']:=QuotedStr('Vendas por família');
              FormVendasFast.frxReport6.Variables['USUARIO']:=QuotedStr(Apelido);
              FormVendasFast.frxReport6.Variables['HEADER1']:=QuotedStr(DM.TBEmpresaEMP_NOME.Value);
              FormVendasFast.frxReport6.Variables['HEADER2']:=QuotedStr(DM.TBEmpresaEMP_FONE1.Value+' - '+DM.TBEmpresaEMP_EMAIL.Value);
              FormVendasFast.frxReport6.Variables['HEADER3']:=QuotedStr(DM.TBEmpresaEMP_CNPJ.Value);
              FormVendasFast.frxReport6.Variables['DATAINICIAL']:=QuotedStr(MaskEdit1.Text);
              FormVendasFast.frxReport6.Variables['DATAFINAL']:=QuotedStr(MaskEdit2.Text);
              FormVendasFast.frxReport6.Variables['VED_ENTREGUE']:=QuotedStr(ComboBox7.Text);
              FormVendasFast.frxReport6.Variables['VED_STATUS']:=QuotedStr(ComboBox4.Text);
              FormVendasFast.frxReport6.Variables['VED_VIAINTERNET']:=QuotedStr(ComboBox6.Text);
              FormVendasFast.frxReport6.Variables['CLI_CODIGO']:=QuotedStr(Edit3.Text);
              FormVendasFast.frxReport6.Variables['CLI_NOME']:=QuotedStr(Edit4.Text);
              FormVendasFast.frxReport6.Variables['FAM_CODIGO']:=QuotedStr(Edit15.Text);
              FormVendasFast.frxReport6.Variables['FAM_DESCRICAO']:=QuotedStr(Edit16.Text);
              FormVendasFast.frxReport6.Variables['PRO_CODIGO']:=QuotedStr(Edit8.Text);
              FormVendasFast.frxReport6.Variables['PRO_NOME']:=QuotedStr(Edit9.Text);
              FormVendasFast.frxReport6.Variables['VEN_CODIGO']:=QuotedStr(Edit1.Text);
              FormVendasFast.frxReport6.Variables['VEN_NOME']:=QuotedStr(Edit2.Text);
              FormVendasFast.frxReport6.Variables['VED_ENTRADASAIDA']:=QuotedStr(ComboBox8.Text);
              FormVendasFast.frxReport6.Variables['NAT_DEVOLUCAO']:=QuotedStr(ComboBox9.Text);
              PDF:=ExportarFast(DM,FormVendasFast.frxReport6,FormVendasFast);
              FormVendasFast.Free;
              FormVendasFast:=nil;
              {$ENDREGION}
            end;
        21: begin
              {$REGION 'Vendas por grupo'}
              if Edit4.Text<>'' then Where:=Where+' and VED_CLIENTE='+QuotedStr(Edit3.Text);
              if Edit2.Text<>'' then Where:=Where+' and VED_VENDEDOR='+QuotedStr(Edit1.Text);
              if Edit6.Text<>'' then Where:=Where+' and PRO_GRUPO='+QuotedStr(Edit5.Text);
              if Edit9.Text<>'' then Where:=Where+' and VEI_PRODUTO='+QuotedStr(Edit8.Text);
              if Edit20.Text<>'' then Where:=Where+' and VED_ESTADOCODIGO='+QuotedStr(Edit19.Text);
              if ComboBox4.Text='ABERTAS' then Where:=Where+' and VED_STATUS='+QuotedStr('A');
              if ComboBox4.Text='CANCELADAS' then Where:=Where+' and VED_STATUS='+QuotedStr('C');
              if ComboBox4.Text='FINALIZADAS' then Where:=Where+' and VED_STATUS='+QuotedStr('F');
              if ComboBox4.Text='INUTILIZADAS' then Where:=Where+' and VED_STATUS='+QuotedStr('I');
              if ComboBox6.Text='SIM - ABERTOS' then Where:=Where+' and (VED_VIAINTERNET='+QuotedStr('S')+' and VED_VIAINTERNETSTATUS='+QuotedStr('A')+')';
              if ComboBox6.Text='SIM - FINALIZADOS' then Where:=Where+' and (VED_VIAINTERNET='+QuotedStr('S')+' and VED_VIAINTERNETSTATUS='+QuotedStr('F')+')';
              if ComboBox6.Text='NAO' then Where:=Where+' and VED_VIAINTERNET='+QuotedStr('N');
              if ComboBox7.Text='SIM' then Where:=Where+' and VED_ENTREGUE='+QuotedStr('S');
              if ComboBox7.Text='NAO' then Where:=Where+' and VED_ENTREGUE='+QuotedStr('N');
              if ComboBox8.Text='ENTRADA' then Where:=Where+' and VED_ENTRADASAIDA='+QuotedStr('E');
              if ComboBox8.Text='SAIDA' then Where:=Where+' and VED_ENTRADASAIDA='+QuotedStr('S');
              if ComboBox9.Text='SIM' then Where:=Where+' and NAT_DEVOLUCAO='+QuotedStr('S');
              if ComboBox9.Text='NAO' then Where:=Where+' and NAT_DEVOLUCAO='+QuotedStr('N');

              FormVendasFast:=CriarFormVendasFast(DM);
              FormVendasFast.QY05.Close;
              FormVendasFast.QY05.SQL.Clear;
              FormVendasFast.QY05.SQL.Add(
                'select VEI_DESCRICAO, VEI_DESCVALOR, VEI_PRODUTO, VEI_QUANTIDADE, VEI_VALORTOTAL, VEI_VALORUNIT, VEI_VENDA, '+
                'VED_NOME, VED_CLIENTE, VED_VENDEDOR, VED_DTEMISSAO, PRO_GRUPO, GRU_DESCRICAO from VENDASITENS '+
                'left join VENDAS on VEI_VENDA=VED_CODIGO '+
                'left join PRODUTOS on VEI_PRODUTO=PRO_CODIGO '+
                'left join GRUPOS on PRO_GRUPO=GRU_CODIGO '+
                'left join NATUREZAS on VED_CFOP=NAT_CODIGO '+
                'where VED_DTEMISSAO between :datainicial and :datafinal '+Where+' '+
                'order by GRU_DESCRICAO, VEI_DESCRICAO, VED_NOME, VED_CODIGO desc');
              FormVendasFast.QY05.ParamByName('datainicial').AsDate:=StrToDate(MaskEdit1.Text,FS);
              FormVendasFast.QY05.ParamByName('datafinal').AsDate:=StrToDate(MaskEdit2.Text,FS);
              FormVendasFast.QY05.Open;
              FormVendasFast.frxReport5.Variables['TITULO']:=QuotedStr('Vendas por grupo');
              FormVendasFast.frxReport5.Variables['USUARIO']:=QuotedStr(Apelido);
              FormVendasFast.frxReport5.Variables['HEADER1']:=QuotedStr(DM.TBEmpresaEMP_NOME.Value);
              FormVendasFast.frxReport5.Variables['HEADER2']:=QuotedStr(DM.TBEmpresaEMP_FONE1.Value+' - '+DM.TBEmpresaEMP_EMAIL.Value);
              FormVendasFast.frxReport5.Variables['HEADER3']:=QuotedStr(DM.TBEmpresaEMP_CNPJ.Value);
              FormVendasFast.frxReport5.Variables['DATAINICIAL']:=QuotedStr(MaskEdit1.Text);
              FormVendasFast.frxReport5.Variables['DATAFINAL']:=QuotedStr(MaskEdit2.Text);
              FormVendasFast.frxReport5.Variables['VED_ENTREGUE']:=QuotedStr(ComboBox7.Text);
              FormVendasFast.frxReport5.Variables['VED_STATUS']:=QuotedStr(ComboBox4.Text);
              FormVendasFast.frxReport5.Variables['VED_VIAINTERNET']:=QuotedStr(ComboBox6.Text);
              FormVendasFast.frxReport5.Variables['CLI_CODIGO']:=QuotedStr(Edit3.Text);
              FormVendasFast.frxReport5.Variables['CLI_NOME']:=QuotedStr(Edit4.Text);
              FormVendasFast.frxReport5.Variables['GRU_CODIGO']:=QuotedStr(Edit5.Text);
              FormVendasFast.frxReport5.Variables['GRU_DESCRICAO']:=QuotedStr(Edit6.Text);
              FormVendasFast.frxReport5.Variables['PRO_CODIGO']:=QuotedStr(Edit8.Text);
              FormVendasFast.frxReport5.Variables['PRO_NOME']:=QuotedStr(Edit9.Text);
              FormVendasFast.frxReport5.Variables['VEN_CODIGO']:=QuotedStr(Edit1.Text);
              FormVendasFast.frxReport5.Variables['VEN_NOME']:=QuotedStr(Edit2.Text);
              FormVendasFast.frxReport5.Variables['ESD_CODIGO']:=QuotedStr(Edit19.Text);
              FormVendasFast.frxReport5.Variables['ESD_NOME']:=QuotedStr(Edit20.Text);
              FormVendasFast.frxReport5.Variables['VED_ENTRADASAIDA']:=QuotedStr(ComboBox8.Text);
              FormVendasFast.frxReport5.Variables['NAT_DEVOLUCAO']:=QuotedStr(ComboBox9.Text);
              PDF:=ExportarFast(DM,FormVendasFast.frxReport5,FormVendasFast);
              FormVendasFast.Free;
              FormVendasFast:=nil;
              {$ENDREGION}
            end;
        22: begin
              {$REGION 'Vendas por marca'}
              if Edit4.Text<>'' then Where:=Where+' and VED_CLIENTE='+QuotedStr(Edit3.Text);
              if Edit2.Text<>'' then Where:=Where+' and VED_VENDEDOR='+QuotedStr(Edit1.Text);
              if Edit12.Text<>'' then Where:=Where+' and PRO_MARCA='+QuotedStr(Edit11.Text);
              if Edit9.Text<>'' then Where:=Where+' and VEI_PRODUTO='+QuotedStr(Edit8.Text);
              if ComboBox4.Text='ABERTAS' then Where:=Where+' and VED_STATUS='+QuotedStr('A');
              if ComboBox4.Text='CANCELADAS' then Where:=Where+' and VED_STATUS='+QuotedStr('C');
              if ComboBox4.Text='FINALIZADAS' then Where:=Where+' and VED_STATUS='+QuotedStr('F');
              if ComboBox4.Text='INUTILIZADAS' then Where:=Where+' and VED_STATUS='+QuotedStr('I');
              if ComboBox6.Text='SIM - ABERTOS' then Where:=Where+' and (VED_VIAINTERNET='+QuotedStr('S')+' and VED_VIAINTERNETSTATUS='+QuotedStr('A')+')';
              if ComboBox6.Text='SIM - FINALIZADOS' then Where:=Where+' and (VED_VIAINTERNET='+QuotedStr('S')+' and VED_VIAINTERNETSTATUS='+QuotedStr('F')+')';
              if ComboBox6.Text='NAO' then Where:=Where+' and VED_VIAINTERNET='+QuotedStr('N');
              if ComboBox7.Text='SIM' then Where:=Where+' and VED_ENTREGUE='+QuotedStr('S');
              if ComboBox7.Text='NAO' then Where:=Where+' and VED_ENTREGUE='+QuotedStr('N');
              if ComboBox8.Text='ENTRADA' then Where:=Where+' and VED_ENTRADASAIDA='+QuotedStr('E');
              if ComboBox8.Text='SAIDA' then Where:=Where+' and VED_ENTRADASAIDA='+QuotedStr('S');
              if ComboBox9.Text='SIM' then Where:=Where+' and NAT_DEVOLUCAO='+QuotedStr('S');
              if ComboBox9.Text='NAO' then Where:=Where+' and NAT_DEVOLUCAO='+QuotedStr('N');

              FormVendasFast:=CriarFormVendasFast(DM);
              FormVendasFast.QY07.Close;
              FormVendasFast.QY07.SQL.Clear;
              FormVendasFast.QY07.SQL.Add(
                'select VEI_DESCRICAO, VEI_DESCVALOR, VEI_PRODUTO, VEI_QUANTIDADE, VEI_VALORTOTAL, VEI_VALORUNIT, VEI_VENDA, '+
                'VED_NOME, VED_CLIENTE, VED_VENDEDOR, VED_DTEMISSAO, PRO_MARCA, MAR_DESCRICAO from VENDASITENS '+
                'left join VENDAS on VEI_VENDA=VED_CODIGO '+
                'left join PRODUTOS on VEI_PRODUTO=PRO_CODIGO '+
                'left join MARCAS on PRO_MARCA=MAR_CODIGO '+
                'left join NATUREZAS on VED_CFOP=NAT_CODIGO '+
                'where VED_DTEMISSAO between :datainicial and :datafinal '+Where+' '+
                'order by MAR_DESCRICAO, VEI_DESCRICAO, VED_NOME, VED_CODIGO desc');
              FormVendasFast.QY07.ParamByName('datainicial').AsDate:=StrToDate(MaskEdit1.Text,FS);
              FormVendasFast.QY07.ParamByName('datafinal').AsDate:=StrToDate(MaskEdit2.Text,FS);
              FormVendasFast.QY07.Open;
              FormVendasFast.frxReport7.Variables['TITULO']:=QuotedStr('Vendas por marca');
              FormVendasFast.frxReport7.Variables['USUARIO']:=QuotedStr(Apelido);
              FormVendasFast.frxReport7.Variables['HEADER1']:=QuotedStr(DM.TBEmpresaEMP_NOME.Value);
              FormVendasFast.frxReport7.Variables['HEADER2']:=QuotedStr(DM.TBEmpresaEMP_FONE1.Value+' - '+DM.TBEmpresaEMP_EMAIL.Value);
              FormVendasFast.frxReport7.Variables['HEADER3']:=QuotedStr(DM.TBEmpresaEMP_CNPJ.Value);
              FormVendasFast.frxReport7.Variables['DATAINICIAL']:=QuotedStr(MaskEdit1.Text);
              FormVendasFast.frxReport7.Variables['DATAFINAL']:=QuotedStr(MaskEdit2.Text);
              FormVendasFast.frxReport7.Variables['VED_ENTREGUE']:=QuotedStr(ComboBox7.Text);
              FormVendasFast.frxReport7.Variables['VED_STATUS']:=QuotedStr(ComboBox4.Text);
              FormVendasFast.frxReport7.Variables['VED_VIAINTERNET']:=QuotedStr(ComboBox6.Text);
              FormVendasFast.frxReport7.Variables['CLI_CODIGO']:=QuotedStr(Edit3.Text);
              FormVendasFast.frxReport7.Variables['CLI_NOME']:=QuotedStr(Edit4.Text);
              FormVendasFast.frxReport7.Variables['MAR_CODIGO']:=QuotedStr(Edit11.Text);
              FormVendasFast.frxReport7.Variables['MAR_DESCRICAO']:=QuotedStr(Edit12.Text);
              FormVendasFast.frxReport7.Variables['PRO_CODIGO']:=QuotedStr(Edit8.Text);
              FormVendasFast.frxReport7.Variables['PRO_NOME']:=QuotedStr(Edit9.Text);
              FormVendasFast.frxReport7.Variables['VEN_CODIGO']:=QuotedStr(Edit1.Text);
              FormVendasFast.frxReport7.Variables['VEN_NOME']:=QuotedStr(Edit2.Text);
              FormVendasFast.frxReport7.Variables['VED_ENTRADASAIDA']:=QuotedStr(ComboBox8.Text);
              FormVendasFast.frxReport7.Variables['NAT_DEVOLUCAO']:=QuotedStr(ComboBox9.Text);
              PDF:=ExportarFast(DM,FormVendasFast.frxReport7,FormVendasFast);
              FormVendasFast.Free;
              FormVendasFast:=nil;
              {$ENDREGION}
            end;
        23: begin
              {$REGION 'Vendas por produto'}
              if Edit2.Text<>'' then Where:=Where+' and VED_VENDEDOR='+QuotedStr(Edit1.Text);
              if Edit9.Text<>'' then Where:=Where+' and VEI_PRODUTO='+QuotedStr(Edit8.Text);
              if ComboBox4.Text='ABERTAS' then Where:=Where+' and VED_STATUS='+QuotedStr('A');
              if ComboBox4.Text='CANCELADAS' then Where:=Where+' and VED_STATUS='+QuotedStr('C');
              if ComboBox4.Text='FINALIZADAS' then Where:=Where+' and VED_STATUS='+QuotedStr('F');
              if ComboBox4.Text='INUTILIZADAS' then Where:=Where+' and VED_STATUS='+QuotedStr('I');
              FormVendasFast:=CriarFormVendasFast(DM);
              FormVendasFast.QY13.Close;
              FormVendasFast.QY13.SQL.Clear;
              FormVendasFast.QY13.SQL.Add(
                'select VEI_PRECOCUSTO, VEI_PRODUTO, VEI_QUANTIDADE, VEI_VALORTOTAL, VEI_VALORUNIT, VED_CLIENTE, '+
                'VED_CODIGO, VED_DTEMISSAO, VED_NFE, VED_NOME, VED_STATUS, VED_VALORTOTAL, PRO_NOME from VENDASITENS '+
                'left join VENDAS on VEI_VENDA=VED_CODIGO '+
                'left join PRODUTOS on VEI_PRODUTO=PRO_CODIGO '+
                'where VED_DTEMISSAO between :datainicial and :datafinal '+Where+' '+
                'order by PRO_NOME, VED_DTEMISSAO');
              FormVendasFast.QY13.ParamByName('datainicial').AsDate:=StrToDate(MaskEdit1.Text,FS);
              FormVendasFast.QY13.ParamByName('datafinal').AsDate:=StrToDate(MaskEdit2.Text,FS);
              FormVendasFast.QY13.Open;
              FormVendasFast.frxReport13.Variables['TITULO']:=QuotedStr('Vendas por produto');
              FormVendasFast.frxReport13.Variables['USUARIO']:=QuotedStr(Apelido);
              FormVendasFast.frxReport13.Variables['HEADER1']:=QuotedStr(DM.TBEmpresaEMP_NOME.Value);
              FormVendasFast.frxReport13.Variables['HEADER2']:=QuotedStr(DM.TBEmpresaEMP_FONE1.Value+' - '+DM.TBEmpresaEMP_EMAIL.Value);
              FormVendasFast.frxReport13.Variables['HEADER3']:=QuotedStr(DM.TBEmpresaEMP_CNPJ.Value);
              FormVendasFast.frxReport13.Variables['DATAINICIAL']:=QuotedStr(MaskEdit1.Text);
              FormVendasFast.frxReport13.Variables['DATAFINAL']:=QuotedStr(MaskEdit2.Text);
              FormVendasFast.frxReport13.Variables['VED_STATUS']:=QuotedStr(ComboBox4.Text);
              FormVendasFast.frxReport13.Variables['PRO_CODIGO']:=QuotedStr(Edit8.Text);
              FormVendasFast.frxReport13.Variables['PRO_NOME']:=QuotedStr(Edit9.Text);
              FormVendasFast.frxReport13.Variables['VEN_CODIGO']:=QuotedStr(Edit1.Text);
              FormVendasFast.frxReport13.Variables['VEN_NOME']:=QuotedStr(Edit2.Text);
              PDF:=ExportarFast(DM,FormVendasFast.frxReport13,FormVendasFast);
              FormVendasFast.Free;
              FormVendasFast:=nil;
              {$ENDREGION}
            end;
        24: begin
              {$REGION 'Vendas por ramo de atividade'}
              if ComboBox5.Text='EMISSAO PEDIDO' then Where:=Where+' VED_DTEMISSAO between :datainicial and :datafinal' else
              if ComboBox5.Text='EMISSAO NOTA' then Where:=Where+' NFE_DTEMISSAO between :datainicial and :datafinal' else
              if ComboBox5.Text='DATA ENTREGA' then Where:=Where+' VED_DTENTREGA between :datainicial and :datafinal';
              if Edit4.Text<>'' then Where:=Where+' and VED_CLIENTE='+QuotedStr(Edit3.Text);
              if Edit2.Text<>'' then Where:=Where+' and VED_VENDEDOR='+QuotedStr(Edit1.Text);
              if Edit22.Text<>'' then Where:=Where+' and CLI_ATIVIDADE='+QuotedStr(Edit21.Text);
              if Edit24.Text<>'' then Where:=Where+' and CLI_LOCALTRABALHO='+QuotedStr(Edit23.Text);
              if ComboBox4.Text='ABERTAS' then Where:=Where+' and VED_STATUS='+QuotedStr('A');
              if ComboBox4.Text='CANCELADAS' then Where:=Where+' and VED_STATUS='+QuotedStr('C');
              if ComboBox4.Text='FINALIZADAS' then Where:=Where+' and VED_STATUS='+QuotedStr('F');
              if ComboBox4.Text='INUTILIZADAS' then Where:=Where+' and VED_STATUS='+QuotedStr('I');
              if ComboBox6.Text='SIM - ABERTOS' then Where:=Where+' and (VED_VIAINTERNET='+QuotedStr('S')+' and VED_VIAINTERNETSTATUS='+QuotedStr('A')+')';
              if ComboBox6.Text='SIM - FINALIZADOS' then Where:=Where+' and (VED_VIAINTERNET='+QuotedStr('S')+' and VED_VIAINTERNETSTATUS='+QuotedStr('F')+')';
              if ComboBox6.Text='NAO' then Where:=Where+' and VED_VIAINTERNET='+QuotedStr('N');
              if ComboBox7.Text='SIM' then Where:=Where+' and VED_ENTREGUE='+QuotedStr('S');
              if ComboBox7.Text='NAO' then Where:=Where+' and VED_ENTREGUE='+QuotedStr('N');
              FormVendasFast:=CriarFormVendasFast(DM);
              FormVendasFast.QY08.Close;
              FormVendasFast.QY08.SQL.Clear;
              FormVendasFast.QY08.SQL.Add(
                'select VED_CLIENTE, VED_CODIGO, VED_DTEMISSAO, VED_DESCPORC, VED_FORMAPAGTO, VED_NFE, VED_NOME, VED_STATUS, VED_VALORTOTAL, '+
                'VED_VENDEDOR, VED_VIAINTERNET, VED_VIAINTERNETSTATUS, NFE_DTEMISSAO, CLI_ATIVIDADE, CLI_LOCALTRABALHO, ATI_DESCRICAO, VEN_NOME from VENDAS '+
                'left join CLIENTES on VED_CLIENTE=CLI_CODIGO '+
                'left join ATIVIDADES on CLI_ATIVIDADE=ATI_CODIGO '+
                'left join VENDEDORES on VED_VENDEDOR=VEN_CODIGO '+
                'left join NFE on VED_NFE=NFE_CODIGO '+
                'where '+Where+' '+
                'order by ATI_DESCRICAO, VED_NOME, VED_CODIGO desc');
              FormVendasFast.QY08.ParamByName('datainicial').AsDate:=StrToDate(MaskEdit1.Text,FS);
              FormVendasFast.QY08.ParamByName('datafinal').AsDate:=StrToDate(MaskEdit2.Text,FS);
              FormVendasFast.QY08.Open;
              FormVendasFast.frxReport8.Variables['TITULO']:=QuotedStr('Vendas por ramo de atividade');
              FormVendasFast.frxReport8.Variables['USUARIO']:=QuotedStr(Apelido);
              FormVendasFast.frxReport8.Variables['HEADER1']:=QuotedStr(DM.TBEmpresaEMP_NOME.Value);
              FormVendasFast.frxReport8.Variables['HEADER2']:=QuotedStr(DM.TBEmpresaEMP_FONE1.Value+' - '+DM.TBEmpresaEMP_EMAIL.Value);
              FormVendasFast.frxReport8.Variables['HEADER3']:=QuotedStr(DM.TBEmpresaEMP_CNPJ.Value);
              FormVendasFast.frxReport8.Variables['DATAINICIAL']:=QuotedStr(MaskEdit1.Text);
              FormVendasFast.frxReport8.Variables['DATAFINAL']:=QuotedStr(MaskEdit2.Text);
              FormVendasFast.frxReport8.Variables['DATA']:=QuotedStr(ComboBox5.Text);
              FormVendasFast.frxReport8.Variables['VED_ENTREGUE']:=QuotedStr(ComboBox7.Text);
              FormVendasFast.frxReport8.Variables['VED_STATUS']:=QuotedStr(ComboBox4.Text);
              FormVendasFast.frxReport8.Variables['VED_VIAINTERNET']:=QuotedStr(ComboBox6.Text);
              FormVendasFast.frxReport8.Variables['CLI_CODIGO']:=QuotedStr(Edit3.Text);
              FormVendasFast.frxReport8.Variables['CLI_NOME']:=QuotedStr(Edit4.Text);
              FormVendasFast.frxReport8.Variables['VEN_CODIGO']:=QuotedStr(Edit1.Text);
              FormVendasFast.frxReport8.Variables['VEN_NOME']:=QuotedStr(Edit2.Text);
              FormVendasFast.frxReport8.Variables['ATI_CODIGO']:=QuotedStr(Edit21.Text);
              FormVendasFast.frxReport8.Variables['ATI_DESCRICAO']:=QuotedStr(Edit22.Text);
              FormVendasFast.frxReport8.Variables['LCA_CODIGO']:=QuotedStr(Edit23.Text);
              FormVendasFast.frxReport8.Variables['LCA_DESCRICAO']:=QuotedStr(Edit24.Text);
              PDF:=ExportarFast(DM,FormVendasFast.frxReport8,FormVendasFast);
              FormVendasFast.Free;
              FormVendasFast:=nil;
              {$ENDREGION}
            end;
        25: begin
              {$REGION 'Vendas por vendedor analitico'}
              if ComboBox5.Text='EMISSAO PEDIDO' then Where:=Where+' VED_DTEMISSAO between :datainicial and :datafinal' else
              if ComboBox5.Text='EMISSAO NOTA' then Where:=Where+' NFE_DTEMISSAO between :datainicial and :datafinal' else
              if ComboBox5.Text='DATA ENTREGA' then Where:=Where+' VED_DTENTREGA between :datainicial and :datafinal';
              if Edit4.Text<>'' then Where:=Where+' and VED_CLIENTE='+QuotedStr(Edit3.Text);
              if Edit2.Text<>'' then Where:=Where+' and VED_VENDEDOR='+QuotedStr(Edit1.Text);
              if Edit24.Text<>'' then Where:=Where+' and CLI_LOCALTRABALHO='+QuotedStr(Edit23.Text);
              if ComboBox4.Text='ABERTAS' then Where:=Where+' and VED_STATUS='+QuotedStr('A');
              if ComboBox4.Text='CANCELADAS' then Where:=Where+' and VED_STATUS='+QuotedStr('C');
              if ComboBox4.Text='FINALIZADAS' then Where:=Where+' and VED_STATUS='+QuotedStr('F');
              if ComboBox4.Text='INUTILIZADAS' then Where:=Where+' and VED_STATUS='+QuotedStr('I');
              if ComboBox6.Text='SIM - ABERTOS' then Where:=Where+' and (VED_VIAINTERNET='+QuotedStr('S')+' and VED_VIAINTERNETSTATUS='+QuotedStr('A')+')';
              if ComboBox6.Text='SIM - FINALIZADOS' then Where:=Where+' and (VED_VIAINTERNET='+QuotedStr('S')+' and VED_VIAINTERNETSTATUS='+QuotedStr('F')+')';
              if ComboBox6.Text='NAO' then Where:=Where+' and VED_VIAINTERNET='+QuotedStr('N');
              if ComboBox7.Text='SIM' then Where:=Where+' and VED_ENTREGUE='+QuotedStr('S');
              if ComboBox7.Text='NAO' then Where:=Where+' and VED_ENTREGUE='+QuotedStr('N');
              if ComboBox8.Text='ENTRADA' then Where:=Where+' and VED_ENTRADASAIDA='+QuotedStr('E');
              if ComboBox8.Text='SAIDA' then Where:=Where+' and VED_ENTRADASAIDA='+QuotedStr('S');
              if ComboBox9.Text='SIM' then Where:=Where+' and NAT_DEVOLUCAO='+QuotedStr('S');
              if ComboBox9.Text='NAO' then Where:=Where+' and NAT_DEVOLUCAO='+QuotedStr('N');
    
              FormVendasFast:=CriarFormVendasFast(DM);
              FormVendasFast.QY04.Close;
              FormVendasFast.QY04.SQL.Clear;
              FormVendasFast.QY04.SQL.Add(
                'select VED_CLIENTE, VED_CODIGO, VED_DTEMISSAO, VED_DESCPORC, VED_FORMAPAGTO, VED_NFE, VED_NOME, VED_STATUS, VED_TOTALITENS, '+
                'VED_VALORTOTAL, VED_VENDEDOR, VED_VIAINTERNET, VED_VIAINTERNETSTATUS, CLI_FANTASIA, NFE_DTEMISSAO, VEN_NOME, '+
                'case when CLI_DTCADASTRO between :datainicial and :datafinal then true else false end as NOVO from VENDAS '+
                'left join CLIENTES on VED_CLIENTE=CLI_CODIGO '+
                'left join VENDEDORES on VED_VENDEDOR=VEN_CODIGO '+
                'left join NFE on VED_NFE=NFE_CODIGO '+
                'left join NATUREZAS on VED_CFOP=NAT_CODIGO '+
                'where '+Where+' '+
                'order by VEN_NOME, VED_NOME, VED_DTEMISSAO desc');
              FormVendasFast.QY04.ParamByName('datainicial').AsDate:=StrToDate(MaskEdit1.Text,FS);
              FormVendasFast.QY04.ParamByName('datafinal').AsDate:=StrToDate(MaskEdit2.Text,FS);
              FormVendasFast.QY04.Open;
              FormVendasFast.frxReport4.Variables['TITULO']:=QuotedStr('Vendas por vendedor analítico');
              FormVendasFast.frxReport4.Variables['USUARIO']:=QuotedStr(Apelido);
              FormVendasFast.frxReport4.Variables['HEADER1']:=QuotedStr(DM.TBEmpresaEMP_NOME.Value);
              FormVendasFast.frxReport4.Variables['HEADER2']:=QuotedStr(DM.TBEmpresaEMP_FONE1.Value+' - '+DM.TBEmpresaEMP_EMAIL.Value);
              FormVendasFast.frxReport4.Variables['HEADER3']:=QuotedStr(DM.TBEmpresaEMP_CNPJ.Value);
              FormVendasFast.frxReport4.Variables['DATAINICIAL']:=QuotedStr(MaskEdit1.Text);
              FormVendasFast.frxReport4.Variables['DATAFINAL']:=QuotedStr(MaskEdit2.Text);
              FormVendasFast.frxReport4.Variables['DATA']:=QuotedStr(ComboBox5.Text);
              FormVendasFast.frxReport4.Variables['VED_ENTREGUE']:=QuotedStr(ComboBox7.Text);
              FormVendasFast.frxReport4.Variables['VED_STATUS']:=QuotedStr(ComboBox4.Text);
              FormVendasFast.frxReport4.Variables['VED_VIAINTERNET']:=QuotedStr(ComboBox6.Text);
              FormVendasFast.frxReport4.Variables['VED_ENTRADASAIDA']:=QuotedStr(ComboBox8.Text);
              FormVendasFast.frxReport4.Variables['CLI_CODIGO']:=QuotedStr(Edit3.Text);
              FormVendasFast.frxReport4.Variables['CLI_NOME']:=QuotedStr(Edit4.Text);
              FormVendasFast.frxReport4.Variables['VEN_CODIGO']:=QuotedStr(Edit1.Text);
              FormVendasFast.frxReport4.Variables['VEN_NOME']:=QuotedStr(Edit2.Text);
              FormVendasFast.frxReport4.Variables['FANTASIA']:=QuotedStr(DM.TBParametrosPAR_IMPRIMIRNOMEFANTASIA.Value);
              FormVendasFast.frxReport4.Variables['LCA_CODIGO']:=QuotedStr(Edit23.Text);
              FormVendasFast.frxReport4.Variables['LCA_DESCRICAO']:=QuotedStr(Edit24.Text);
              FormVendasFast.frxReport4.Variables['NAT_DEVOLUCAO']:=QuotedStr(ComboBox9.Text);
              PDF:=ExportarFast(DM,FormVendasFast.frxReport4,FormVendasFast);
              FormVendasFast.Free;
              FormVendasFast:=nil;
              {$ENDREGION}
            end;
        26: begin
              {$REGION 'Vendas por vendedor e cidade'}
              if Edit2.Text<>'' then Where:=Where+' and VED_VENDEDOR='+QuotedStr(Edit1.Text);
              if Edit4.Text<>'' then Where:=Where+' and VED_CLIENTE='+QuotedStr(Edit3.Text);
              if Edit18.Text<>'' then Where:=Where+' and VED_CIDADECODIGO='+QuotedStr(Edit17.Text);
              if ComboBox4.Text='ABERTAS' then Where:=Where+' and VED_STATUS='+QuotedStr('A');
              if ComboBox4.Text='CANCELADAS' then Where:=Where+' and VED_STATUS='+QuotedStr('C');
              if ComboBox4.Text='FINALIZADAS' then Where:=Where+' and VED_STATUS='+QuotedStr('F');
              if ComboBox4.Text='INUTILIZADAS' then Where:=Where+' and VED_STATUS='+QuotedStr('I');
              FormVendasFast:=CriarFormVendasFast(DM);
              FormVendasFast.QY19.Close;
              FormVendasFast.QY19.SQL.Clear;
              FormVendasFast.QY19.SQL.Add(
                'select VED_CIDADE, VED_CIDADECODIGO, VED_CLIENTE, VED_CODIGO, VED_DESCPORC, VED_DTEMISSAO, VED_FORMAPAGTO, '+
                'VED_NOME, VED_TOTALITENS, VED_VALORTOTAL, VED_VENDEDOR, VEN_NOME from VENDAS '+
                'left join VENDEDORES on VED_VENDEDOR=VEN_CODIGO '+
                'where VED_DTEMISSAO between :datainicial and :datafinal '+Where+' '+
                'order by VEN_NOME, VED_CIDADE, VED_NOME, VED_CODIGO desc');
              FormVendasFast.QY19.ParamByName('datainicial').AsDate:=StrToDate(MaskEdit1.Text,FS);
              FormVendasFast.QY19.ParamByName('datafinal').AsDate:=StrToDate(MaskEdit2.Text,FS);
              FormVendasFast.QY19.Open;
              FormVendasFast.frxReport19.Variables['TITULO']:=QuotedStr('Vendas por vendedor e cidade');
              FormVendasFast.frxReport19.Variables['USUARIO']:=QuotedStr(Apelido);
              FormVendasFast.frxReport19.Variables['HEADER1']:=QuotedStr(DM.TBEmpresaEMP_NOME.Value);
              FormVendasFast.frxReport19.Variables['HEADER2']:=QuotedStr(DM.TBEmpresaEMP_FONE1.Value+' - '+DM.TBEmpresaEMP_EMAIL.Value);
              FormVendasFast.frxReport19.Variables['HEADER3']:=QuotedStr(DM.TBEmpresaEMP_CNPJ.Value);
              FormVendasFast.frxReport19.Variables['DATAINICIAL']:=QuotedStr(MaskEdit1.Text);
              FormVendasFast.frxReport19.Variables['DATAFINAL']:=QuotedStr(MaskEdit2.Text);
              FormVendasFast.frxReport19.Variables['VED_STATUS']:=QuotedStr(ComboBox4.Text);
              FormVendasFast.frxReport19.Variables['CID_CODIGO']:=QuotedStr(Edit17.Text);
              FormVendasFast.frxReport19.Variables['CID_NOME']:=QuotedStr(Edit18.Text);
              FormVendasFast.frxReport19.Variables['CLI_CODIGO']:=QuotedStr(Edit3.Text);
              FormVendasFast.frxReport19.Variables['CLI_NOME']:=QuotedStr(Edit4.Text);
              FormVendasFast.frxReport19.Variables['VEN_CODIGO']:=QuotedStr(Edit1.Text);
              FormVendasFast.frxReport19.Variables['VEN_NOME']:=QuotedStr(Edit2.Text);
              PDF:=ExportarFast(DM,FormVendasFast.frxReport19,FormVendasFast);
              FormVendasFast.Free;
              FormVendasFast:=nil;
              {$ENDREGION}
            end;
        27: begin
              {$REGION 'Vendas por vendedor e estado'}
              if Edit2.Text<>'' then Where:=Where+' and VED_VENDEDOR='+QuotedStr(Edit1.Text);
              if Edit4.Text<>'' then Where:=Where+' and VED_CLIENTE='+QuotedStr(Edit3.Text);
              if Edit20.Text<>'' then Where:=Where+' and VED_ESTADOCODIGO='+QuotedStr(Edit19.Text);
              if ComboBox4.Text='ABERTAS' then Where:=Where+' and VED_STATUS='+QuotedStr('A');
              if ComboBox4.Text='CANCELADAS' then Where:=Where+' and VED_STATUS='+QuotedStr('C');
              if ComboBox4.Text='FINALIZADAS' then Where:=Where+' and VED_STATUS='+QuotedStr('F');
              if ComboBox4.Text='INUTILIZADAS' then Where:=Where+' and VED_STATUS='+QuotedStr('I');
              FormVendasFast:=CriarFormVendasFast(DM);
              FormVendasFast.QY20.Close;
              FormVendasFast.QY20.SQL.Clear;
              FormVendasFast.QY20.SQL.Add(
                'select VED_CIDADE, VED_CIDADECODIGO, VED_CLIENTE, VED_CODIGO, VED_DESCPORC, VED_DTEMISSAO, VED_ESTADO, VED_ESTADOCODIGO, '+
                'VED_FORMAPAGTO, VED_NOME, VED_TOTALITENS, VED_VALORTOTAL, VED_VENDEDOR, VEN_NOME from VENDAS '+
                'left join VENDEDORES on VED_VENDEDOR=VEN_CODIGO '+
                'where VED_DTEMISSAO between :datainicial and :datafinal '+Where+' '+
                'order by VEN_NOME, VED_ESTADO, VED_NOME, VED_CODIGO desc');
              FormVendasFast.QY20.ParamByName('datainicial').AsDate:=StrToDate(MaskEdit1.Text,FS);
              FormVendasFast.QY20.ParamByName('datafinal').AsDate:=StrToDate(MaskEdit2.Text,FS);
              FormVendasFast.QY20.Open;
              FormVendasFast.frxReport20.Variables['TITULO']:=QuotedStr('Vendas por vendedor e estado');
              FormVendasFast.frxReport20.Variables['USUARIO']:=QuotedStr(Apelido);
              FormVendasFast.frxReport20.Variables['HEADER1']:=QuotedStr(DM.TBEmpresaEMP_NOME.Value);
              FormVendasFast.frxReport20.Variables['HEADER2']:=QuotedStr(DM.TBEmpresaEMP_FONE1.Value+' - '+DM.TBEmpresaEMP_EMAIL.Value);
              FormVendasFast.frxReport20.Variables['HEADER3']:=QuotedStr(DM.TBEmpresaEMP_CNPJ.Value);
              FormVendasFast.frxReport20.Variables['DATAINICIAL']:=QuotedStr(MaskEdit1.Text);
              FormVendasFast.frxReport20.Variables['DATAFINAL']:=QuotedStr(MaskEdit2.Text);
              FormVendasFast.frxReport20.Variables['VED_STATUS']:=QuotedStr(ComboBox4.Text);
              FormVendasFast.frxReport20.Variables['ESD_CODIGO']:=QuotedStr(Edit17.Text);
              FormVendasFast.frxReport20.Variables['ESD_NOME']:=QuotedStr(Edit18.Text);
              FormVendasFast.frxReport20.Variables['CLI_CODIGO']:=QuotedStr(Edit3.Text);
              FormVendasFast.frxReport20.Variables['CLI_NOME']:=QuotedStr(Edit4.Text);
              FormVendasFast.frxReport20.Variables['VEN_CODIGO']:=QuotedStr(Edit1.Text);
              FormVendasFast.frxReport20.Variables['VEN_NOME']:=QuotedStr(Edit2.Text);
              PDF:=ExportarFast(DM,FormVendasFast.frxReport20,FormVendasFast);
              FormVendasFast.Free;
              FormVendasFast:=nil;
              {$ENDREGION}
            end;
        28: begin
              {$REGION 'Vendas por vendedor e tipo de frete'}
              if Edit2.Text<>'' then Where:=Where+' and VED_VENDEDOR='+QuotedStr(Edit1.Text);
              if Edit4.Text<>'' then Where:=Where+' and VED_CLIENTE='+QuotedStr(Edit3.Text);
              if ComboBox4.Text='ABERTAS' then Where:=Where+' and VED_STATUS='+QuotedStr('A');
              if ComboBox4.Text='CANCELADAS' then Where:=Where+' and VED_STATUS='+QuotedStr('C');
              if ComboBox4.Text='FINALIZADAS' then Where:=Where+' and VED_STATUS='+QuotedStr('F');
              if ComboBox4.Text='INUTILIZADAS' then Where:=Where+' and VED_STATUS='+QuotedStr('I');
              FormVendasFast:=CriarFormVendasFast(DM);
              FormVendasFast.QY18.Close;
              FormVendasFast.QY18.SQL.Clear;
              FormVendasFast.QY18.SQL.Add(
                'select VED_CLIENTE, VED_CODIGO, VED_DESCPORC, VED_DTEMISSAO, VED_EXPEDIDOPOR, VED_FRETE, VED_NOME, '+
                'VED_TOTALITENS, VED_TRANSPNOME, VED_VALORFRETE, VED_VALORTOTAL, VED_VENDEDOR, VEN_NOME from VENDAS '+
                'left join VENDEDORES on VED_VENDEDOR=VEN_CODIGO '+
                'where VED_DTEMISSAO between :datainicial and :datafinal '+
                'and VED_FRETE='+QuotedStr(ComboBox2.Text)+' '+Where+' '+
                'order by VED_VENDEDOR, VED_NOME, VED_CODIGO desc');
              FormVendasFast.QY18.ParamByName('datainicial').AsDate:=StrToDate(MaskEdit1.Text,FS);
              FormVendasFast.QY18.ParamByName('datafinal').AsDate:=StrToDate(MaskEdit2.Text,FS);
              FormVendasFast.QY18.Open;
              FormVendasFast.frxReport18.Variables['TITULO']:=QuotedStr('Vendas por vendedor e tipo de frete');
              FormVendasFast.frxReport18.Variables['USUARIO']:=QuotedStr(Apelido);
              FormVendasFast.frxReport18.Variables['HEADER1']:=QuotedStr(DM.TBEmpresaEMP_NOME.Value);
              FormVendasFast.frxReport18.Variables['HEADER2']:=QuotedStr(DM.TBEmpresaEMP_FONE1.Value+' - '+DM.TBEmpresaEMP_EMAIL.Value);
              FormVendasFast.frxReport18.Variables['HEADER3']:=QuotedStr(DM.TBEmpresaEMP_CNPJ.Value);
              FormVendasFast.frxReport18.Variables['DATAINICIAL']:=QuotedStr(MaskEdit1.Text);
              FormVendasFast.frxReport18.Variables['DATAFINAL']:=QuotedStr(MaskEdit2.Text);
              FormVendasFast.frxReport18.Variables['VED_FRETE']:=QuotedStr(ComboBox2.Text);
              FormVendasFast.frxReport18.Variables['VED_STATUS']:=QuotedStr(ComboBox4.Text);
              FormVendasFast.frxReport18.Variables['CLI_CODIGO']:=QuotedStr(Edit3.Text);
              FormVendasFast.frxReport18.Variables['CLI_NOME']:=QuotedStr(Edit4.Text);
              FormVendasFast.frxReport18.Variables['VEN_CODIGO']:=QuotedStr(Edit1.Text);
              FormVendasFast.frxReport18.Variables['VEN_NOME']:=QuotedStr(Edit2.Text);
              PDF:=ExportarFast(DM,FormVendasFast.frxReport18,FormVendasFast);
              FormVendasFast.Free;
              FormVendasFast:=nil;
              {$ENDREGION}
            end;
        29: begin
              {$REGION 'Vendas por vendedor sintético'}
              if ComboBox5.Text='EMISSAO PEDIDO' then Where:=Where+' VED_DTEMISSAO between :datainicial and :datafinal' else
              if ComboBox5.Text='EMISSAO NOTA' then Where:=Where+' NFE_DTEMISSAO between :datainicial and :datafinal' else
              if ComboBox5.Text='DATA ENTREGA' then Where:=Where+' VED_DTENTREGA between :datainicial and :datafinal';
              if Edit4.Text<>'' then Where:=Where+' and VED_CLIENTE='+QuotedStr(Edit3.Text);
              if Edit2.Text<>'' then Where:=Where+' and VED_VENDEDOR='+QuotedStr(Edit1.Text);
              if ComboBox4.Text='ABERTAS' then Where:=Where+' and VED_STATUS='+QuotedStr('A');
              if ComboBox4.Text='CANCELADAS' then Where:=Where+' and VED_STATUS='+QuotedStr('C');
              if ComboBox4.Text='FINALIZADAS' then Where:=Where+' and VED_STATUS='+QuotedStr('F');
              if ComboBox4.Text='INUTILIZADAS' then Where:=Where+' and VED_STATUS='+QuotedStr('I');
              if ComboBox6.Text='SIM - ABERTOS' then Where:=Where+' and (VED_VIAINTERNET='+QuotedStr('S')+' and VED_VIAINTERNETSTATUS='+QuotedStr('A')+')';
              if ComboBox6.Text='SIM - FINALIZADOS' then Where:=Where+' and (VED_VIAINTERNET='+QuotedStr('S')+' and VED_VIAINTERNETSTATUS='+QuotedStr('F')+')';
              if ComboBox6.Text='NAO' then Where:=Where+' and VED_VIAINTERNET='+QuotedStr('N');
              if ComboBox7.Text='SIM' then Where:=Where+' and VED_ENTREGUE='+QuotedStr('S');
              if ComboBox7.Text='NAO' then Where:=Where+' and VED_ENTREGUE='+QuotedStr('N');
              if ComboBox8.Text='ENTRADA' then Where:=Where+' and VED_ENTRADASAIDA='+QuotedStr('E');
              if ComboBox8.Text='SAIDA' then Where:=Where+' and VED_ENTRADASAIDA='+QuotedStr('S');
              if ComboBox9.Text='SIM' then Where:=Where+' and NAT_DEVOLUCAO='+QuotedStr('S');
              if ComboBox9.Text='NAO' then Where:=Where+' and NAT_DEVOLUCAO='+QuotedStr('N');
    
              FormVendasFast:=CriarFormVendasFast(DM);
              FormVendasFast.QY03.Close;
              FormVendasFast.QY03.SQL.Clear;
              FormVendasFast.QY03.SQL.Add(
                'select VED_VENDEDOR, VED_DTEMISSAO, coalesce(sum(VED_TOTALITENS),0) as TOTALITENS, coalesce(sum(VED_VALORTOTAL),0) as TOTAL, count(VED_VENDEDOR) as QTDE, VEN_NOME from VENDAS '+
                'left join VENDEDORES on VED_VENDEDOR=VEN_CODIGO '+
                'left join NFE on VED_NFE=NFE_CODIGO '+
                'left join NATUREZAS on VED_CFOP=NAT_CODIGO '+
                'where '+Where+' '+
                'group by VED_VENDEDOR, VED_DTEMISSAO, VEN_NOME '+
                'order by VED_VENDEDOR, VED_DTEMISSAO');
              FormVendasFast.QY03.ParamByName('datainicial').AsDate:=StrToDate(MaskEdit1.Text,FS);
              FormVendasFast.QY03.ParamByName('datafinal').AsDate:=StrToDate(MaskEdit2.Text,FS);
              FormVendasFast.QY03.Open;
              FormVendasFast.frxReport3.Variables['TITULO']:=QuotedStr('Vendas por vendedor sintético');
              FormVendasFast.frxReport3.Variables['USUARIO']:=QuotedStr(Apelido);
              FormVendasFast.frxReport3.Variables['HEADER1']:=QuotedStr(DM.TBEmpresaEMP_NOME.Value);
              FormVendasFast.frxReport3.Variables['HEADER2']:=QuotedStr(DM.TBEmpresaEMP_FONE1.Value+' - '+DM.TBEmpresaEMP_EMAIL.Value);
              FormVendasFast.frxReport3.Variables['HEADER3']:=QuotedStr(DM.TBEmpresaEMP_CNPJ.Value);
              FormVendasFast.frxReport3.Variables['DATAINICIAL']:=QuotedStr(MaskEdit1.Text);
              FormVendasFast.frxReport3.Variables['DATAFINAL']:=QuotedStr(MaskEdit2.Text);
              FormVendasFast.frxReport3.Variables['DATA']:=QuotedStr(ComboBox5.Text);
              FormVendasFast.frxReport3.Variables['VED_ENTREGUE']:=QuotedStr(ComboBox7.Text);
              FormVendasFast.frxReport3.Variables['VED_STATUS']:=QuotedStr(ComboBox4.Text);
              FormVendasFast.frxReport3.Variables['VED_VIAINTERNET']:=QuotedStr(ComboBox6.Text);
              FormVendasFast.frxReport3.Variables['VED_ENTRADASAIDA']:=QuotedStr(ComboBox8.Text);
              FormVendasFast.frxReport3.Variables['CLI_CODIGO']:=QuotedStr(Edit3.Text);
              FormVendasFast.frxReport3.Variables['CLI_NOME']:=QuotedStr(Edit4.Text);
              FormVendasFast.frxReport3.Variables['VEN_CODIGO']:=QuotedStr(Edit1.Text);
              FormVendasFast.frxReport3.Variables['VEN_NOME']:=QuotedStr(Edit2.Text);
              FormVendasFast.frxReport3.Variables['NAT_DEVOLUCAO']:=QuotedStr(ComboBox9.Text);
              PDF:=ExportarFast(DM,FormVendasFast.frxReport3,FormVendasFast);
              FormVendasFast.Free;
              FormVendasFast:=nil;
              {$ENDREGION}
            end;
        30: begin
              {$REGION 'Vendas por cliente com itens e data de entrega'}
              if ComboBox5.Text='EMISSAO PEDIDO' then Where:='VED_DTEMISSAO between :datainicial and :datafinal' else
              if ComboBox5.Text='EMISSAO NOTA' then Where:='VED_DTEMISSAO between :datainicial and :datafinal' else
              if ComboBox5.Text='DATA ENTREGA' then Where:='VED_DTENTREGA between :datainicial and :datafinal';
              if Edit4.Text<>'' then Where:=Where+' and VED_CLIENTE='+QuotedStr(Edit3.Text);
              if Edit2.Text<>'' then Where:=Where+' and VED_VENDEDOR='+QuotedStr(Edit1.Text);
              if ComboBox4.Text='ABERTAS' then Where:=Where+' and VED_STATUS='+QuotedStr('A');
              if ComboBox4.Text='CANCELADAS' then Where:=Where+' and VED_STATUS='+QuotedStr('C');
              if ComboBox4.Text='FINALIZADAS' then Where:=Where+' and VED_STATUS='+QuotedStr('F');
              if ComboBox4.Text='INUTILIZADAS' then Where:=Where+' and VED_STATUS='+QuotedStr('I');
              if ComboBox7.Text='SIM' then Where:=Where+' and VED_ENTREGUE='+QuotedStr('S');
              if ComboBox7.Text='NAO' then Where:=Where+' and VED_ENTREGUE='+QuotedStr('N');
    
              FormVendasFast:=CriarFormVendasFast(DM);
              FormVendasFast.QY36.Close;
              FormVendasFast.QY36.SQL.Clear;
              FormVendasFast.QY36.SQL.Add(
                'select VED_CODIGO, VED_CLIENTE, VED_DTEMISSAO, VED_DTENTREGA, VED_NFE, VED_PRODUCAO, '+
                'VED_STATUS, VED_VALORTOTAL, VED_VENDEDOR, CLI_NOME, PRD_STATUS from VENDAS '+
                'left join CLIENTES on VED_CLIENTE=CLI_CODIGO '+
                'left join PRODUCAO on VED_PRODUCAO=PRD_CODIGO '+
                'where '+Where+' '+
                'order by CLI_NOME, VED_DTENTREGA, VED_CODIGO desc');
              FormVendasFast.QY36.ParamByName('datainicial').AsDate:=StrToDate(MaskEdit1.Text,FS);
              FormVendasFast.QY36.ParamByName('datafinal').AsDate:=StrToDate(MaskEdit2.Text,FS);
              FormVendasFast.QY36.Open;
              FormVendasFast.QY36a.Open;
              FormVendasFast.frxReport36.Variables['TITULO']:=QuotedStr('Vendas por cliente com itens e data de entrega');
              FormVendasFast.frxReport36.Variables['USUARIO']:=QuotedStr(Apelido);
              FormVendasFast.frxReport36.Variables['HEADER1']:=QuotedStr(DM.TBEmpresaEMP_NOME.Value);
              FormVendasFast.frxReport36.Variables['HEADER2']:=QuotedStr(DM.TBEmpresaEMP_FONE1.Value+' - '+DM.TBEmpresaEMP_EMAIL.Value);
              FormVendasFast.frxReport36.Variables['HEADER3']:=QuotedStr(DM.TBEmpresaEMP_CNPJ.Value);
              FormVendasFast.frxReport36.Variables['DATAINICIAL']:=QuotedStr(MaskEdit1.Text);
              FormVendasFast.frxReport36.Variables['DATAFINAL']:=QuotedStr(MaskEdit2.Text);
              FormVendasFast.frxReport36.Variables['VED_ENTREGUE']:=QuotedStr(ComboBox7.Text);
              FormVendasFast.frxReport36.Variables['VED_STATUS']:=QuotedStr(ComboBox4.Text);
              FormVendasFast.frxReport36.Variables['CLI_CODIGO']:=QuotedStr(Edit3.Text);
              FormVendasFast.frxReport36.Variables['CLI_NOME']:=QuotedStr(Edit4.Text);
              FormVendasFast.frxReport36.Variables['VEN_CODIGO']:=QuotedStr(Edit1.Text);
              FormVendasFast.frxReport36.Variables['VEN_NOME']:=QuotedStr(Edit2.Text);
              FormVendasFast.frxReport36.Variables['DATA']:=QuotedStr(ComboBox5.Text);
              PDF:=ExportarFast(DM,FormVendasFast.frxReport36,FormVendasFast);
              FormVendasFast.Free;
              FormVendasFast:=nil;
              {$ENDREGION}
            end;
      end; //case.
      //---- fim do BitBtn1Click ----

      if PDF='' then
      raise Exception.Create('O relatório não foi gerado.');
      Result:=RetornoOK(TJSONString.Create(PDF));

    except on ex:Exception do
      begin
        FormMain.Logar(PrefixLog+'(rel'+Format('%.2d',[Numero])+') exception: '+ex.Message);
        Result:=RetornoErro(ex.Message);
      end;
    end;
  finally
    FreeAndNil(FormVendasFast);
  end;
end;

end.