//Atualizacoes:
//2026.12.08 - Criada: os 24 relatorios do ProdutosRel do Firenet para o Angus (ops rel01..rel24 de firenet/produtos), com o codigo
//             do BitBtn1Click copiado (os campos da tela viram registros com o mesmo nome).
//2026.12.08 - Copiado de novo com as correcoes do Firenet: fornecedor (PRO_FORNECEDOR) no relatorio 11, filtros com o alias A no 20.
//2026.12.08 - Ficha tecnica: fotos da pasta do Angus (PastaFotos da unit ProdutosFotos), no lugar do PAR_LOCALFOTOSPRODUTOS.
unit ProdutosRelatorio;

//##############################################################################
// Os relatorios rel01..rel24 sao o BitBtn1Click do ProdutosRel do Firenet    //
// quase literal: o Angus manda os filtros com o nome dos campos do form      //
// (Edit1, ComboBox4, MaskEdit1...) e eles viram registros TCampoRel, entao o //
// SQL e as variaveis do relatorio sao os mesmos.                             //
// Trocas: Application.CreateForm -> CriarFormProdutosFast (conexao da        //
// requisicao), ShowReport -> ExportarFast (PDF base64 com a logo),           //
// DM.UsuarioLogin -> Apelido, AbortIf -> raise, QYAux -> Query1,             //
// AlignText -> AT. Na ficha tecnica, as fotos vem da pasta do Angus          //
// (PastaFotos, unit ProdutosFotos) e a que nao existe vai vazia (o script do //
// relatorio nao carrega); no Firenet ia a logo_empresa_120x60.jpg.           //
// Campos do Angus (ProdutosRel.jsx):                                         //
//   Edit1/2 produto, Edit3/4 grupo, Edit5/6 almoxarifado, Edit7/8 marca,     //
//   Edit9/10 unidade, Edit11/12 fornecedor, Edit13/14 familia, Edit15        //
//   localizacao, MaskEdit1/2 datas (dd/mm/aaaa), ComboBox1 status (TODOS,    //
//   ATIVOS, INATIVOS), 3 composto (TODOS, SIM, NAO), 4 tipo (TODOS, PRODUTO, //
//   SERVIÇO), 5 mostrar quantidade zero (S, N).                              //
// Nao portado: o botao de exportar CSV (PngBitBtn1Click) do Firenet.         //
//##############################################################################

interface

uses System.SysUtils, System.JSON, Horse, DataModFirenet, ProdutosFast, frxClass;

function Relatorio(DM: TDMFirenet; Req: THorseRequest; Numero: Integer): TJSONObject;
function NumeroRelatorio(const Operacao: String): Integer;

function CriarFormProdutosFast(DM: TDMFirenet): TFormProdutosFast;
function ExportarFast(DM: TDMFirenet; Relatorio: TfrxReport; Form: TFormProdutosFast): String;

implementation
uses System.Classes, Main, Funcoes, FireDAC.Comp.Client, ProdutosFotos;

type
  TCampoRel = record
    Text: String;
    ItemIndex: Integer;
  end;

const
  PrefixLog='PRODUTOS.RELATORIO: ';
  TotalRelatorios=24;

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
//rel01..rel24 exatos (cada um e uma funcao no controle de acessos); outra op = 0.
begin
  Result:=StrToIntDef(Copy(Operacao,4,2),0);
  if (Result<1) or (Result>TotalRelatorios) or (Operacao<>Format('rel%.2d',[Result])) then Result:=0;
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

function CriarFormProdutosFast(DM: TDMFirenet): TFormProdutosFast;
//o ProdutosFast com todas as queries e transacoes na conexao da requisicao (a do .dfm aponta para o DM de projeto,
//que pode ser de outra empresa).
var i: Integer;
begin
  Result:=TFormProdutosFast.Create(nil);
  for i:=0 to Result.ComponentCount-1 do
    if Result.Components[i] is TFDQuery then TFDQuery(Result.Components[i]).Connection:=DM.FDConnection1 else
    if Result.Components[i] is TFDTransaction then TFDTransaction(Result.Components[i]).Connection:=DM.FDConnection1;
end;

function ExportarFast(DM: TDMFirenet; Relatorio: TfrxReport; Form: TFormProdutosFast): String;
//ShowReport do Firenet: aqui o PDF em base64, com a logo no Picture1 (nos relatorios que tem).
begin
  CarregarLogoSVGFast(DM,Relatorio);
  Result:=ExportarRelatorioBase64(Relatorio,Form.frxPDFExport1);
end;

function Relatorio(DM: TDMFirenet; Req: THorseRequest; Numero: Integer): TJSONObject;
//rel01..rel24: BitBtn1Click do ProdutosRel do Firenet (Numero = ComboBox2.ItemIndex + 1).
var
  FormProdutosFast: TFormProdutosFast;
  Where, Pasta, Apelido, PDF: String;
  FS: TFormatSettings;
  Data: TDateTime;
  Edit1, Edit2, Edit3, Edit4, Edit5, Edit6, Edit7, Edit8, Edit9, Edit10, Edit11, Edit12, Edit13, Edit14, Edit15,
  ComboBox1, ComboBox3, ComboBox4, ComboBox5,
  MaskEdit1, MaskEdit2: TCampoRel;

  function Campo(const Nome: String): TCampoRel;
  //valor do filtro com o nome do campo do form do Firenet.
  begin
    Result.Text:=Copy(Trim(Req.ContentFields.Field(Nome).AsString),1,100);
    Result.ItemIndex:=0;
  end;

  function Codigo(const Nome: String): TCampoRel;
  //campo de codigo numerico (produto, grupo, almoxarifado...): so numeros, vazio quando nao informado.
  begin
    Result:=Campo(Nome);
    if Result.Text<>'' then Result.Text:=IntToStr(SoNumeros(Result.Text));
  end;

begin
  FormProdutosFast:=nil;
  PDF:='';
  try
    try
      if (Numero<1) or (Numero>TotalRelatorios) then
      raise Exception.Create('Relatório inválido.');

      FS:=TFormatSettings.Create;
      FS.DateSeparator:='/';
      FS.ShortDateFormat:='dd/mm/yyyy';

      Edit1:=Codigo('Edit1');
      Edit2:=Campo('Edit2');
      Edit3:=Codigo('Edit3');
      Edit4:=Campo('Edit4');
      Edit5:=Codigo('Edit5');
      Edit6:=Campo('Edit6');
      Edit7:=Codigo('Edit7');
      Edit8:=Campo('Edit8');
      Edit9:=Campo('Edit9');
      Edit10:=Campo('Edit10');
      Edit11:=Codigo('Edit11');
      Edit12:=Campo('Edit12');
      Edit13:=Codigo('Edit13');
      Edit14:=Campo('Edit14');
      Edit15:=Campo('Edit15');
      ComboBox1:=Campo('ComboBox1');
      ComboBox3:=Campo('ComboBox3');
      ComboBox4:=Campo('ComboBox4');
      ComboBox5:=Campo('ComboBox5');
      MaskEdit1:=Campo('MaskEdit1');
      MaskEdit2:=Campo('MaskEdit2');
      //a ficha tecnica (1) e os compostos de um produto (17) nao usam as datas.
      if not (Numero in [1,17]) then
      begin
        if not TryStrToDate(MaskEdit1.Text,Data,FS) then
        raise Exception.Create('Informe a data inicial (dd/mm/aaaa).');
        if not TryStrToDate(MaskEdit2.Text,Data,FS) then
        raise Exception.Create('Informe a data final (dd/mm/aaaa).');
      end;

      Apelido:=ApelidoUsuario(Req);
      FormMain.Logar(PrefixLog+'(rel'+Format('%.2d',[Numero])+') '+MaskEdit1.Text+' a '+MaskEdit2.Text+' por '+Apelido);

      AbrirEmpresaParametros(DM);
      DM.TBTabPreco.Close;
      DM.TBTabPreco.ParamByName('codigo').AsInteger:=1;
      DM.TBTabPreco.Open;

      //---- BitBtn1Click do ProdutosRel do Firenet ----
      Where:='';
      case Numero-1 of
        00: begin
              {$REGION 'Ficha técnica.'}
              //analisar outra forma de imprimir a descricao em HTML.
              if Trim(Edit2.Text)='' then raise Exception.Create('Selecione um produto.');

              FormProdutosFast:=CriarFormProdutosFast(DM);
              FormProdutosFast.QY03.Close;
              FormProdutosFast.QY13.ParamByName('codigo').AsInteger:=StrToInt(Edit1.Text);
              FormProdutosFast.QY13.Open;
              FormProdutosFast.frxReport13.Variables['TITULO']:=QuotedStr('Ficha Técnica');
              FormProdutosFast.frxReport13.Variables['USUARIO']:=QuotedStr(Apelido);
              FormProdutosFast.frxReport13.Variables['HEADER1']:=QuotedStr(DM.TBEmpresaEMP_NOME.Value);
              FormProdutosFast.frxReport13.Variables['HEADER2']:=QuotedStr(DM.TBEmpresaEMP_FONE1.Value+' - '+DM.TBEmpresaEMP_EMAIL.Value);
              FormProdutosFast.frxReport13.Variables['HEADER3']:=QuotedStr(DM.TBEmpresaEMP_CNPJ.Value);

              DM.Query1.Close;
              DM.Query1.SQL.Clear;
              DM.Query1.SQL.Add(
                'select '+
                '(select first(1) PRF_ARQUIVO from PRODUTOSFOTOS where PRF_PRODUTO=:codigo) as FOTO1, '+
                '(select first(1) skip(1) PRF_ARQUIVO from PRODUTOSFOTOS where PRF_PRODUTO=:codigo) as FOTO2, '+
                '(select first(1) skip(2) PRF_ARQUIVO from PRODUTOSFOTOS where PRF_PRODUTO=:codigo) as FOTO3 '+
                'from RDB$DATABASE');
              DM.Query1.ParamByName('codigo').AsInteger:=StrToInt(Edit1.Text);
              DM.Query1.Open;

              Pasta:=PastaFotos(DM,Req.ContentFields.Field('empresa').AsString,StrToInt(Edit1.Text),True); //fotos do Angus (ProdutosFotos).

              if FileExists(Pasta+DM.Query1.FieldByName('FOTO1').AsString) then
              FormProdutosFast.frxReport13.Variables['FOTO1']:=QuotedStr(Pasta+DM.Query1.FieldByName('FOTO1').AsString) else
              FormProdutosFast.frxReport13.Variables['FOTO1']:=QuotedStr(''); //sem foto.

              if FileExists(Pasta+DM.Query1.FieldByName('FOTO2').AsString) then
              FormProdutosFast.frxReport13.Variables['FOTO2']:=QuotedStr(Pasta+DM.Query1.FieldByName('FOTO2').AsString) else
              FormProdutosFast.frxReport13.Variables['FOTO2']:=QuotedStr(''); //sem foto.

              if FileExists(Pasta+DM.Query1.FieldByName('FOTO3').AsString) then
              FormProdutosFast.frxReport13.Variables['FOTO3']:=QuotedStr(Pasta+DM.Query1.FieldByName('FOTO3').AsString) else
              FormProdutosFast.frxReport13.Variables['FOTO3']:=QuotedStr(''); //sem foto.

              DM.Query1.Close;

              PDF:=ExportarFast(DM,FormProdutosFast.frxReport13,FormProdutosFast);
              FormProdutosFast.Free;
              FormProdutosFast:=nil;
              {$ENDREGION}
            end;
        01: begin
              {$REGION 'Tabela de preços'}
              if Edit14.Text<>'' then Where:=Where+' and PRO_FAMILIA='+QuotedStr(Edit13.Text);
              if Edit4.Text <>'' then Where:=Where+' and PRO_GRUPO='+QuotedStr(Edit3.Text);
              if Edit8.Text <>'' then Where:=Where+' and PRO_MARCA='+QuotedStr(Edit7.Text);
              if Edit12.Text<>'' then Where:=Where+' and PRO_FORNECEDOR='+QuotedStr(Edit11.Text);
              if Edit10.Text<>'' then Where:=Where+' and PRO_UNIDADE='+QuotedStr(Edit9.Text);
              if ComboBox1.Text='ATIVOS' then Where:=Where+' and PRO_STATUS=''A''' else
              if ComboBox1.Text='INATIVOS' then Where:=Where+' and PRO_STATUS=''I''';
              if ComboBox4.Text='PRODUTO' then Where:=Where+' and PRO_TIPO=''P''' else
              if ComboBox4.Text='SERVIÇO' then Where:=Where+' and PRO_TIPO=''S''';
              FormProdutosFast:=CriarFormProdutosFast(DM);
              FormProdutosFast.QY03.Close;
              FormProdutosFast.QY03.SQL.Clear;
              FormProdutosFast.QY03.SQL.Add(
                'select PRO_CODIGO, PRO_GRUPO, PRO_NOME, PRO_PRECOVENDA, PRO_PRECO1, PRO_PRECO2, PRO_PRECO3, '+
                'PRO_PRECO4, PRO_PRECO5, PRO_PRECO6, PRO_UNIDADE, GRU_DESCRICAO from PRODUTOS '+
                'left join GRUPOS on PRO_GRUPO=GRU_CODIGO '+
                'where PRO_DTCADASTRO between :datainicial and :datafinal '+Where+' '+
                'order by GRU_DESCRICAO, PRO_NOME');
              FormProdutosFast.QY03.ParamByName('datainicial').AsDate:=StrToDate(MaskEdit1.Text,FS);
              FormProdutosFast.QY03.ParamByName('datafinal').AsDate:=StrToDate(MaskEdit2.Text,FS);
              FormProdutosFast.QY03.Open;
              FormProdutosFast.frxReport3.Variables['TITULO']:=QuotedStr('Tabela de Preços');
              FormProdutosFast.frxReport3.Variables['USUARIO']:=QuotedStr(Apelido);
              FormProdutosFast.frxReport3.Variables['HEADER1']:=QuotedStr(DM.TBEmpresaEMP_NOME.Value);
              FormProdutosFast.frxReport3.Variables['HEADER2']:=QuotedStr(DM.TBEmpresaEMP_FONE1.Value+' - '+DM.TBEmpresaEMP_EMAIL.Value);
              FormProdutosFast.frxReport3.Variables['HEADER3']:=QuotedStr(DM.TBEmpresaEMP_CNPJ.Value);
              FormProdutosFast.frxReport3.Variables['DATAINICIAL']:=QuotedStr(MaskEdit1.Text);
              FormProdutosFast.frxReport3.Variables['DATAFINAL']:=QuotedStr(MaskEdit2.Text);
              FormProdutosFast.frxReport3.Variables['STATUS']:=QuotedStr(ComboBox1.Text);
              FormProdutosFast.frxReport3.Variables['TIPO']:=QuotedStr(ComboBox4.Text);
              FormProdutosFast.frxReport3.Variables['FAM_CODIGO']:=QuotedStr(Edit13.Text);
              FormProdutosFast.frxReport3.Variables['FAM_DESCRICAO']:=QuotedStr(Edit14.Text);
              FormProdutosFast.frxReport3.Variables['GRU_CODIGO']:=QuotedStr(Edit3.Text);
              FormProdutosFast.frxReport3.Variables['GRU_DESCRICAO']:=QuotedStr(Edit4.Text);
              FormProdutosFast.frxReport3.Variables['MAR_CODIGO']:=QuotedStr(Edit7.Text);
              FormProdutosFast.frxReport3.Variables['MAR_DESCRICAO']:=QuotedStr(Edit8.Text);
              FormProdutosFast.frxReport3.Variables['FOR_CODIGO']:=QuotedStr(Edit11.Text);
              FormProdutosFast.frxReport3.Variables['FOR_NOME']:=QuotedStr(Edit12.Text);
              FormProdutosFast.frxReport3.Variables['UNI_CODIGO']:=QuotedStr(Edit9.Text);
              FormProdutosFast.frxReport3.Variables['UNI_DESCRICAO']:=QuotedStr(Edit10.Text);
              FormProdutosFast.frxReport3.Variables['TABELA1']:=QuotedStr(DM.TBTabPrecoTAB_DESCRICAO1.Text);
              FormProdutosFast.frxReport3.Variables['TABELA2']:=QuotedStr(DM.TBTabPrecoTAB_DESCRICAO2.Text);
              FormProdutosFast.frxReport3.Variables['TABELA3']:=QuotedStr(DM.TBTabPrecoTAB_DESCRICAO3.Text);
              FormProdutosFast.frxReport3.Variables['TABELA4']:=QuotedStr(DM.TBTabPrecoTAB_DESCRICAO4.Text);
              FormProdutosFast.frxReport3.Variables['TABELA5']:=QuotedStr(DM.TBTabPrecoTAB_DESCRICAO5.Text);
              FormProdutosFast.frxReport3.Variables['TABELA6']:=QuotedStr(DM.TBTabPrecoTAB_DESCRICAO6.Text);
              PDF:=ExportarFast(DM,FormProdutosFast.frxReport3,FormProdutosFast);
              FormProdutosFast.Free;
              FormProdutosFast:=nil;
              {$ENDREGION}
            end;
        02: begin
              {$REGION 'Tabela de preços sem agrupamento'}
              if Edit14.Text<>'' then Where:=Where+' and PRO_FAMILIA='+QuotedStr(Edit13.Text);
              if Edit4.Text <>'' then Where:=Where+' and PRO_GRUPO='+QuotedStr(Edit3.Text);
              if Edit8.Text <>'' then Where:=Where+' and PRO_MARCA='+QuotedStr(Edit7.Text);
              if Edit12.Text<>'' then Where:=Where+' and PRO_FORNECEDOR='+QuotedStr(Edit11.Text);
              if Edit10.Text<>'' then Where:=Where+' and PRO_UNIDADE='+QuotedStr(Edit9.Text);
              if ComboBox1.Text='ATIVOS' then Where:=Where+' and PRO_STATUS=''A''' else
              if ComboBox1.Text='INATIVOS' then Where:=Where+' and PRO_STATUS=''I''';
              if ComboBox4.Text='PRODUTO' then Where:=Where+' and PRO_TIPO=''P''' else
              if ComboBox4.Text='SERVIÇO' then Where:=Where+' and PRO_TIPO=''S''';
              FormProdutosFast:=CriarFormProdutosFast(DM);
              FormProdutosFast.QY18.Close;
              FormProdutosFast.QY18.SQL.Clear;
              FormProdutosFast.QY18.SQL.Add(
                'select PRO_CODIGO, PRO_GRUPO, PRO_NOME, PRO_PRECOVENDA, PRO_PRECO1, PRO_PRECO2, PRO_PRECO3, '+
                'PRO_PRECO4, PRO_PRECO5, PRO_PRECO6, PRO_UNIDADE, GRU_DESCRICAO from PRODUTOS '+
                'left join GRUPOS on PRO_GRUPO=GRU_CODIGO '+
                'where PRO_DTCADASTRO between :datainicial and :datafinal '+Where+' '+
                'order by PRO_NOME');
              FormProdutosFast.QY18.ParamByName('datainicial').AsDate:=StrToDate(MaskEdit1.Text,FS);
              FormProdutosFast.QY18.ParamByName('datafinal').AsDate:=StrToDate(MaskEdit2.Text,FS);
              FormProdutosFast.QY18.Open;
              FormProdutosFast.frxReport18.Variables['TITULO']:=QuotedStr('Tabela de Preços');
              FormProdutosFast.frxReport18.Variables['USUARIO']:=QuotedStr(Apelido);
              FormProdutosFast.frxReport18.Variables['HEADER1']:=QuotedStr(DM.TBEmpresaEMP_NOME.Value);
              FormProdutosFast.frxReport18.Variables['HEADER2']:=QuotedStr(DM.TBEmpresaEMP_FONE1.Value+' - '+DM.TBEmpresaEMP_EMAIL.Value);
              FormProdutosFast.frxReport18.Variables['HEADER3']:=QuotedStr(DM.TBEmpresaEMP_CNPJ.Value);
              FormProdutosFast.frxReport18.Variables['DATAINICIAL']:=QuotedStr(MaskEdit1.Text);
              FormProdutosFast.frxReport18.Variables['DATAFINAL']:=QuotedStr(MaskEdit2.Text);
              FormProdutosFast.frxReport18.Variables['STATUS']:=QuotedStr(ComboBox1.Text);
              FormProdutosFast.frxReport18.Variables['TIPO']:=QuotedStr(ComboBox4.Text);
              FormProdutosFast.frxReport18.Variables['FAM_CODIGO']:=QuotedStr(Edit13.Text);
              FormProdutosFast.frxReport18.Variables['FAM_DESCRICAO']:=QuotedStr(Edit14.Text);
              FormProdutosFast.frxReport18.Variables['GRU_CODIGO']:=QuotedStr(Edit3.Text);
              FormProdutosFast.frxReport18.Variables['GRU_DESCRICAO']:=QuotedStr(Edit4.Text);
              FormProdutosFast.frxReport18.Variables['MAR_CODIGO']:=QuotedStr(Edit7.Text);
              FormProdutosFast.frxReport18.Variables['MAR_DESCRICAO']:=QuotedStr(Edit8.Text);
              FormProdutosFast.frxReport18.Variables['FOR_CODIGO']:=QuotedStr(Edit11.Text);
              FormProdutosFast.frxReport18.Variables['FOR_NOME']:=QuotedStr(Edit12.Text);
              FormProdutosFast.frxReport18.Variables['UNI_CODIGO']:=QuotedStr(Edit9.Text);
              FormProdutosFast.frxReport18.Variables['UNI_DESCRICAO']:=QuotedStr(Edit10.Text);
              FormProdutosFast.frxReport18.Variables['TABELA1']:=QuotedStr(DM.TBTabPrecoTAB_DESCRICAO1.Text);
              FormProdutosFast.frxReport18.Variables['TABELA2']:=QuotedStr(DM.TBTabPrecoTAB_DESCRICAO2.Text);
              FormProdutosFast.frxReport18.Variables['TABELA3']:=QuotedStr(DM.TBTabPrecoTAB_DESCRICAO3.Text);
              FormProdutosFast.frxReport18.Variables['TABELA4']:=QuotedStr(DM.TBTabPrecoTAB_DESCRICAO4.Text);
              FormProdutosFast.frxReport18.Variables['TABELA5']:=QuotedStr(DM.TBTabPrecoTAB_DESCRICAO5.Text);
              FormProdutosFast.frxReport18.Variables['TABELA6']:=QuotedStr(DM.TBTabPrecoTAB_DESCRICAO6.Text);
              PDF:=ExportarFast(DM,FormProdutosFast.frxReport18,FormProdutosFast);
              FormProdutosFast.Free;
              FormProdutosFast:=nil;
              {$ENDREGION}
            end;
        03: begin
              {$REGION 'Produtos no período'}
              //if Edit6.Text <>'' then Where:=Where+' and PRO_ALMOXARIFADO='+QuotedStr(Edit5.Text);
              if Edit14.Text<>'' then Where:=Where+' and PRO_FAMILIA='+QuotedStr(Edit13.Text);
              if Edit4.Text <>'' then Where:=Where+' and PRO_GRUPO='+QuotedStr(Edit3.Text);
              if Edit8.Text <>'' then Where:=Where+' and PRO_MARCA='+QuotedStr(Edit7.Text);
              if Edit12.Text<>'' then Where:=Where+' and PRO_FORNECEDOR='+QuotedStr(Edit11.Text);
              if Edit10.Text<>'' then Where:=Where+' and PRO_UNIDADE='+QuotedStr(Edit9.Text);
              if ComboBox1.Text='ATIVOS' then Where:=Where+' and PRO_STATUS=''A''' else
              if ComboBox1.Text='INATIVOS' then Where:=Where+' and PRO_STATUS=''I''';
              if ComboBox4.Text='PRODUTO' then Where:=Where+' and PRO_TIPO=''P''' else
              if ComboBox4.Text='SERVIÇO' then Where:=Where+' and PRO_TIPO=''S''';
              if ComboBox3.Text='SIM' then Where:=Where+' and PRO_COMPOSTO=''S''' else
              if ComboBox3.Text='NAO' then Where:=Where+' and PRO_COMPOSTO=''N''';
              FormProdutosFast:=CriarFormProdutosFast(DM);
              FormProdutosFast.QY01.Close;
              FormProdutosFast.QY01.SQL.Clear;
              FormProdutosFast.QY01.SQL.Add(
                'select PRO_CODIGO, PRO_DTCADASTRO, PRO_ESTOQUEATUAL, PRO_ESTOQUEMAX, PRO_ESTOQUEMIN, PRO_FAMILIA, PRO_FORNECEDOR, '+
                'PRO_GRUPO, PRO_LOCALIZACAO, PRO_MARCA, PRO_NOME, PRO_PRECOVENDA, PRO_UNIDADE, FAM_DESCRICAO, FOR_NOME, GRU_DESCRICAO, MAR_DESCRICAO from PRODUTOS '+
                'left join FAMILIAS on PRO_FAMILIA=FAM_CODIGO '+
                'left join FORNECEDORES on PRO_FORNECEDOR=FOR_CODIGO '+
                'left join GRUPOS on PRO_GRUPO=GRU_CODIGO '+
                'left join MARCAS on PRO_MARCA=MAR_CODIGO '+
                'where PRO_DTCADASTRO between :datainicial and :datafinal '+Where+' '+
                'order by FAM_DESCRICAO, GRU_DESCRICAO, PRO_NOME');
              FormProdutosFast.QY01.ParamByName('datainicial').AsDate:=StrToDate(MaskEdit1.Text,FS);
              FormProdutosFast.QY01.ParamByName('datafinal').AsDate:=StrToDate(MaskEdit2.Text,FS);
              FormProdutosFast.QY01.Open;
              FormProdutosFast.frxReport1.Variables['TITULO']:=QuotedStr('Produtos');
              FormProdutosFast.frxReport1.Variables['USUARIO']:=QuotedStr(Apelido);
              FormProdutosFast.frxReport1.Variables['HEADER1']:=QuotedStr(DM.TBEmpresaEMP_NOME.Value);
              FormProdutosFast.frxReport1.Variables['HEADER2']:=QuotedStr(DM.TBEmpresaEMP_FONE1.Value+' - '+DM.TBEmpresaEMP_EMAIL.Value);
              FormProdutosFast.frxReport1.Variables['HEADER3']:=QuotedStr(DM.TBEmpresaEMP_CNPJ.Value);
              FormProdutosFast.frxReport1.Variables['DATAINICIAL']:=QuotedStr(MaskEdit1.Text);
              FormProdutosFast.frxReport1.Variables['DATAFINAL']:=QuotedStr(MaskEdit2.Text);
              FormProdutosFast.frxReport1.Variables['STATUS']:=QuotedStr(ComboBox1.Text);
              FormProdutosFast.frxReport1.Variables['TIPO']:=QuotedStr(ComboBox4.Text);
              FormProdutosFast.frxReport1.Variables['COMPOSTO']:=QuotedStr(ComboBox3.Text);
              FormProdutosFast.frxReport1.Variables['ALM_CODIGO']:=QuotedStr(''); //neste nao vai almoxarifado.
              FormProdutosFast.frxReport1.Variables['ALM_DESCRICAO']:=QuotedStr('NAO SE APLICA');
              FormProdutosFast.frxReport1.Variables['FAM_CODIGO']:=QuotedStr(Edit13.Text);
              FormProdutosFast.frxReport1.Variables['FAM_DESCRICAO']:=QuotedStr(Edit14.Text);
              FormProdutosFast.frxReport1.Variables['GRU_CODIGO']:=QuotedStr(Edit3.Text);
              FormProdutosFast.frxReport1.Variables['GRU_DESCRICAO']:=QuotedStr(Edit4.Text);
              FormProdutosFast.frxReport1.Variables['MAR_CODIGO']:=QuotedStr(Edit7.Text);
              FormProdutosFast.frxReport1.Variables['MAR_DESCRICAO']:=QuotedStr(Edit8.Text);
              FormProdutosFast.frxReport1.Variables['FOR_CODIGO']:=QuotedStr(Edit11.Text);
              FormProdutosFast.frxReport1.Variables['FOR_NOME']:=QuotedStr(Edit12.Text);
              FormProdutosFast.frxReport1.Variables['UNI_CODIGO']:=QuotedStr(Edit9.Text);
              FormProdutosFast.frxReport1.Variables['UNI_DESCRICAO']:=QuotedStr(Edit10.Text);
              PDF:=ExportarFast(DM,FormProdutosFast.frxReport1,FormProdutosFast);
              FormProdutosFast.Free;
              FormProdutosFast:=nil;
              {$ENDREGION}
            end;
        04: begin
              {$REGION 'Produtos com quantidade abaixo da mínima.'}
              //if Edit6.Text <>'' then Where:=Where+' and PRQ_ALMOXARIFADO='+QuotedStr(Edit5.Text);
              if Edit14.Text<>'' then Where:=Where+' and PRO_FAMILIA='+QuotedStr(Edit13.Text);
              if Edit4.Text <>'' then Where:=Where+' and PRO_GRUPO='+QuotedStr(Edit3.Text);
              if Edit8.Text <>'' then Where:=Where+' and PRO_MARCA='+QuotedStr(Edit7.Text);
              if Edit12.Text<>'' then Where:=Where+' and PRO_FORNECEDOR='+QuotedStr(Edit11.Text);
              if Edit10.Text<>'' then Where:=Where+' and PRO_UNIDADE='+QuotedStr(Edit9.Text);
              if ComboBox1.Text='ATIVOS' then Where:=Where+' and PRO_STATUS=''A''' else
              if ComboBox1.Text='INATIVOS' then Where:=Where+' and PRO_STATUS=''I''';
              if ComboBox4.Text='PRODUTO' then Where:=Where+' and PRO_TIPO=''P''' else
              if ComboBox4.Text='SERVIÇO' then Where:=Where+' and PRO_TIPO=''S''';
              if ComboBox3.Text='SIM' then Where:=Where+' and PRO_COMPOSTO=''S''' else
              if ComboBox3.Text='NAO' then Where:=Where+' and PRO_COMPOSTO=''N''';
              FormProdutosFast:=CriarFormProdutosFast(DM);
              FormProdutosFast.QY01.Close;
              FormProdutosFast.QY01.SQL.Clear;
              if Edit6.Text<>'' then //almoxarifado.
              FormProdutosFast.QY01.SQL.Add(
                'select PRO_CODIGO, PRO_DTCADASTRO, PRO_ESTOQUEATUAL, PRO_ESTOQUEMAX, PRO_ESTOQUEMIN, PRO_FAMILIA, PRO_FORNECEDOR, '+
                'PRO_GRUPO, PRO_LOCALIZACAO, PRO_MARCA, PRO_NOME, PRO_PRECOVENDA, PRO_UNIDADE, FAM_DESCRICAO, FOR_NOME, GRU_DESCRICAO, MAR_DESCRICAO from PRODUTOSQTDE '+
                'left join PRODUTOS on PRQ_PRODUTO=PRO_CODIGO '+
                'left join FAMILIAS on PRO_FAMILIA=FAM_CODIGO '+
                'left join FORNECEDORES on PRO_FORNECEDOR=FOR_CODIGO '+
                'left join GRUPOS on PRO_GRUPO=GRU_CODIGO '+
                'left join MARCAS on PRO_MARCA=MAR_CODIGO '+
                'where PRO_DTCADASTRO between :datainicial and :datafinal and PRQ_ALMOXARIFADO='+QuotedStr(Edit5.Text)+' and (PRQ_QUANTIDADE<PRO_ESTOQUEMIN and PRO_ESTOQUEMIN<>0) '+Where+' '+
                'order by FAM_DESCRICAO, GRU_DESCRICAO, PRO_NOME') else
              FormProdutosFast.QY01.SQL.Add(
                'select PRO_CODIGO, PRO_DTCADASTRO, PRO_ESTOQUEATUAL, PRO_ESTOQUEMAX, PRO_ESTOQUEMIN, PRO_FAMILIA, PRO_FORNECEDOR, '+
                'PRO_GRUPO, PRO_LOCALIZACAO, PRO_MARCA, PRO_NOME, PRO_PRECOVENDA, PRO_UNIDADE, FAM_DESCRICAO, FOR_NOME, GRU_DESCRICAO, MAR_DESCRICAO from PRODUTOS '+
                'left join FAMILIAS on PRO_FAMILIA=FAM_CODIGO '+
                'left join FORNECEDORES on PRO_FORNECEDOR=FOR_CODIGO '+
                'left join GRUPOS on PRO_GRUPO=GRU_CODIGO '+
                'left join MARCAS on PRO_MARCA=MAR_CODIGO '+
                'where PRO_DTCADASTRO between :datainicial and :datafinal and (PRO_ESTOQUEATUAL<PRO_ESTOQUEMIN and PRO_ESTOQUEMIN<>0) '+Where+' '+
                'order by FAM_DESCRICAO, GRU_DESCRICAO, PRO_NOME');
              FormProdutosFast.QY01.ParamByName('datainicial').AsDate:=StrToDate(MaskEdit1.Text,FS);
              FormProdutosFast.QY01.ParamByName('datafinal').AsDate:=StrToDate(MaskEdit2.Text,FS);
              FormProdutosFast.QY01.Open;
              FormProdutosFast.frxReport1.Variables['TITULO']:=QuotedStr('Produtos com quantidade abaixo da mínima');
              FormProdutosFast.frxReport1.Variables['USUARIO']:=QuotedStr(Apelido);
              FormProdutosFast.frxReport1.Variables['HEADER1']:=QuotedStr(DM.TBEmpresaEMP_NOME.Value);
              FormProdutosFast.frxReport1.Variables['HEADER2']:=QuotedStr(DM.TBEmpresaEMP_FONE1.Value+' - '+DM.TBEmpresaEMP_EMAIL.Value);
              FormProdutosFast.frxReport1.Variables['HEADER3']:=QuotedStr(DM.TBEmpresaEMP_CNPJ.Value);
              FormProdutosFast.frxReport1.Variables['DATAINICIAL']:=QuotedStr(MaskEdit1.Text);
              FormProdutosFast.frxReport1.Variables['DATAFINAL']:=QuotedStr(MaskEdit2.Text);
              FormProdutosFast.frxReport1.Variables['STATUS']:=QuotedStr(ComboBox1.Text);
              FormProdutosFast.frxReport1.Variables['TIPO']:=QuotedStr(ComboBox4.Text);
              FormProdutosFast.frxReport1.Variables['COMPOSTO']:=QuotedStr(ComboBox3.Text);
              FormProdutosFast.frxReport1.Variables['ALM_CODIGO']:=QuotedStr(Edit5.Text);
              FormProdutosFast.frxReport1.Variables['ALM_DESCRICAO']:=QuotedStr(Edit6.Text);
              FormProdutosFast.frxReport1.Variables['FAM_CODIGO']:=QuotedStr(Edit13.Text);
              FormProdutosFast.frxReport1.Variables['FAM_DESCRICAO']:=QuotedStr(Edit14.Text);
              FormProdutosFast.frxReport1.Variables['GRU_CODIGO']:=QuotedStr(Edit3.Text);
              FormProdutosFast.frxReport1.Variables['GRU_DESCRICAO']:=QuotedStr(Edit4.Text);
              FormProdutosFast.frxReport1.Variables['MAR_CODIGO']:=QuotedStr(Edit7.Text);
              FormProdutosFast.frxReport1.Variables['MAR_DESCRICAO']:=QuotedStr(Edit8.Text);
              FormProdutosFast.frxReport1.Variables['FOR_CODIGO']:=QuotedStr(Edit11.Text);
              FormProdutosFast.frxReport1.Variables['FOR_NOME']:=QuotedStr(Edit12.Text);
              FormProdutosFast.frxReport1.Variables['UNI_CODIGO']:=QuotedStr(Edit9.Text);
              FormProdutosFast.frxReport1.Variables['UNI_DESCRICAO']:=QuotedStr(Edit10.Text);
              PDF:=ExportarFast(DM,FormProdutosFast.frxReport1,FormProdutosFast);
              FormProdutosFast.Free;
              FormProdutosFast:=nil;
              {$ENDREGION}
            end;
        05: begin
              {$REGION 'Produtos com quantidade acima da máxima.'}
              //if Edit6.Text <>'' then Where:=Where+' and PRQ_ALMOXARIFADO='+QuotedStr(Edit5.Text);
              if Edit14.Text<>'' then Where:=Where+' and PRO_FAMILIA='+QuotedStr(Edit13.Text);
              if Edit4.Text <>'' then Where:=Where+' and PRO_GRUPO='+QuotedStr(Edit3.Text);
              if Edit8.Text <>'' then Where:=Where+' and PRO_MARCA='+QuotedStr(Edit7.Text);
              if Edit12.Text<>'' then Where:=Where+' and PRO_FORNECEDOR='+QuotedStr(Edit11.Text);
              if Edit10.Text<>'' then Where:=Where+' and PRO_UNIDADE='+QuotedStr(Edit9.Text);
              if ComboBox1.Text='ATIVOS' then Where:=Where+' and PRO_STATUS=''A''' else
              if ComboBox1.Text='INATIVOS' then Where:=Where+' and PRO_STATUS=''I''';
              if ComboBox4.Text='PRODUTO' then Where:=Where+' and PRO_TIPO=''P''' else
              if ComboBox4.Text='SERVIÇO' then Where:=Where+' and PRO_TIPO=''S''';
              if ComboBox3.Text='SIM' then Where:=Where+' and PRO_COMPOSTO=''S''' else
              if ComboBox3.Text='NAO' then Where:=Where+' and PRO_COMPOSTO=''N''';
              FormProdutosFast:=CriarFormProdutosFast(DM);
              FormProdutosFast.QY01.Close;
              FormProdutosFast.QY01.SQL.Clear;
              if Edit6.Text<>'' then //almoxarifado.
              FormProdutosFast.QY01.SQL.Add(
                'select PRO_CODIGO, PRO_DTCADASTRO, PRO_ESTOQUEATUAL, PRO_ESTOQUEMAX, PRO_ESTOQUEMIN, PRO_FAMILIA, PRO_FORNECEDOR, '+
                'PRO_GRUPO, PRO_LOCALIZACAO, PRO_MARCA, PRO_NOME, PRO_PRECOVENDA, PRO_UNIDADE, FAM_DESCRICAO, FOR_NOME, GRU_DESCRICAO, MAR_DESCRICAO from PRODUTOSQTDE '+
                'left join PRODUTOS on PRQ_PRODUTO=PRO_CODIGO '+
                'left join FAMILIAS on PRO_FAMILIA=FAM_CODIGO '+
                'left join FORNECEDORES on PRO_FORNECEDOR=FOR_CODIGO '+
                'left join GRUPOS on PRO_GRUPO=GRU_CODIGO '+
                'left join MARCAS on PRO_MARCA=MAR_CODIGO '+
                'where PRO_DTCADASTRO between :datainicial and :datafinal and PRQ_ALMOXARIFADO='+QuotedStr(Edit5.Text)+' and (PRQ_QUANTIDADE>PRO_ESTOQUEMAX and PRO_ESTOQUEMAX<>0) '+Where+' '+
                'order by FAM_DESCRICAO, GRU_DESCRICAO, PRO_NOME') else
              FormProdutosFast.QY01.SQL.Add(
                'select PRO_CODIGO, PRO_DTCADASTRO, PRO_ESTOQUEATUAL, PRO_ESTOQUEMAX, PRO_ESTOQUEMIN, PRO_FAMILIA, PRO_FORNECEDOR, '+
                'PRO_GRUPO, PRO_LOCALIZACAO, PRO_MARCA, PRO_NOME, PRO_PRECOVENDA, PRO_UNIDADE, FAM_DESCRICAO, FOR_NOME, GRU_DESCRICAO, MAR_DESCRICAO from PRODUTOS '+
                'left join FAMILIAS on PRO_FAMILIA=FAM_CODIGO '+
                'left join FORNECEDORES on PRO_FORNECEDOR=FOR_CODIGO '+
                'left join GRUPOS on PRO_GRUPO=GRU_CODIGO '+
                'left join MARCAS on PRO_MARCA=MAR_CODIGO '+
                'where PRO_DTCADASTRO between :datainicial and :datafinal and (PRO_ESTOQUEATUAL>PRO_ESTOQUEMAX and PRO_ESTOQUEMAX<>0) '+Where+' '+
                'order by FAM_DESCRICAO, GRU_DESCRICAO, PRO_NOME');
              FormProdutosFast.QY01.ParamByName('datainicial').AsDate:=StrToDate(MaskEdit1.Text,FS);
              FormProdutosFast.QY01.ParamByName('datafinal').AsDate:=StrToDate(MaskEdit2.Text,FS);
              FormProdutosFast.QY01.Open;
              FormProdutosFast.frxReport1.Variables['TITULO']:=QuotedStr('Produtos com quantidade acima da máxima');
              FormProdutosFast.frxReport1.Variables['USUARIO']:=QuotedStr(Apelido);
              FormProdutosFast.frxReport1.Variables['HEADER1']:=QuotedStr(DM.TBEmpresaEMP_NOME.Value);
              FormProdutosFast.frxReport1.Variables['HEADER2']:=QuotedStr(DM.TBEmpresaEMP_FONE1.Value+' - '+DM.TBEmpresaEMP_EMAIL.Value);
              FormProdutosFast.frxReport1.Variables['HEADER3']:=QuotedStr(DM.TBEmpresaEMP_CNPJ.Value);
              FormProdutosFast.frxReport1.Variables['DATAINICIAL']:=QuotedStr(MaskEdit1.Text);
              FormProdutosFast.frxReport1.Variables['DATAFINAL']:=QuotedStr(MaskEdit2.Text);
              FormProdutosFast.frxReport1.Variables['STATUS']:=QuotedStr(ComboBox1.Text);
              FormProdutosFast.frxReport1.Variables['TIPO']:=QuotedStr(ComboBox4.Text);
              FormProdutosFast.frxReport1.Variables['COMPOSTO']:=QuotedStr(ComboBox3.Text);
              FormProdutosFast.frxReport1.Variables['ALM_CODIGO']:=QuotedStr(Edit5.Text);
              FormProdutosFast.frxReport1.Variables['ALM_DESCRICAO']:=QuotedStr(Edit6.Text);
              FormProdutosFast.frxReport1.Variables['FAM_CODIGO']:=QuotedStr(Edit13.Text);
              FormProdutosFast.frxReport1.Variables['FAM_DESCRICAO']:=QuotedStr(Edit14.Text);
              FormProdutosFast.frxReport1.Variables['GRU_CODIGO']:=QuotedStr(Edit3.Text);
              FormProdutosFast.frxReport1.Variables['GRU_DESCRICAO']:=QuotedStr(Edit4.Text);
              FormProdutosFast.frxReport1.Variables['MAR_CODIGO']:=QuotedStr(Edit7.Text);
              FormProdutosFast.frxReport1.Variables['MAR_DESCRICAO']:=QuotedStr(Edit8.Text);
              FormProdutosFast.frxReport1.Variables['FOR_CODIGO']:=QuotedStr(Edit11.Text);
              FormProdutosFast.frxReport1.Variables['FOR_NOME']:=QuotedStr(Edit12.Text);
              FormProdutosFast.frxReport1.Variables['UNI_CODIGO']:=QuotedStr(Edit9.Text);
              FormProdutosFast.frxReport1.Variables['UNI_DESCRICAO']:=QuotedStr(Edit10.Text);
              PDF:=ExportarFast(DM,FormProdutosFast.frxReport1,FormProdutosFast);
              FormProdutosFast.Free;
              FormProdutosFast:=nil;
              {$ENDREGION}
            end;
        06: begin
              {$REGION 'Produtos com quantidade abaixo da máxima.'}
              //if Edit6.Text <>'' then Where:=Where+' and PRQ_ALMOXARIFADO='+QuotedStr(Edit5.Text);
              if Edit14.Text<>'' then Where:=Where+' and PRO_FAMILIA='+QuotedStr(Edit13.Text);
              if Edit4.Text <>'' then Where:=Where+' and PRO_GRUPO='+QuotedStr(Edit3.Text);
              if Edit8.Text <>'' then Where:=Where+' and PRO_MARCA='+QuotedStr(Edit7.Text);
              if Edit12.Text<>'' then Where:=Where+' and PRO_FORNECEDOR='+QuotedStr(Edit11.Text);
              if Edit10.Text<>'' then Where:=Where+' and PRO_UNIDADE='+QuotedStr(Edit9.Text);
              if ComboBox1.Text='ATIVOS' then Where:=Where+' and PRO_STATUS=''A''' else
              if ComboBox1.Text='INATIVOS' then Where:=Where+' and PRO_STATUS=''I''';
              if ComboBox4.Text='PRODUTO' then Where:=Where+' and PRO_TIPO=''P''' else
              if ComboBox4.Text='SERVIÇO' then Where:=Where+' and PRO_TIPO=''S''';
              if ComboBox3.Text='SIM' then Where:=Where+' and PRO_COMPOSTO=''S''' else
              if ComboBox3.Text='NAO' then Where:=Where+' and PRO_COMPOSTO=''N''';
              FormProdutosFast:=CriarFormProdutosFast(DM);
              FormProdutosFast.QY01.Close;
              FormProdutosFast.QY01.SQL.Clear;
              if Edit6.Text<>'' then //almoxarifado.
              FormProdutosFast.QY01.SQL.Add(
                'select PRO_CODIGO, PRO_DTCADASTRO, PRO_ESTOQUEATUAL, PRO_ESTOQUEMAX, PRO_ESTOQUEMIN, PRO_FAMILIA, PRO_FORNECEDOR, '+
                'PRO_GRUPO, PRO_LOCALIZACAO, PRO_MARCA, PRO_NOME, PRO_PRECOVENDA, PRO_UNIDADE, FAM_DESCRICAO, FOR_NOME, GRU_DESCRICAO, MAR_DESCRICAO from PRODUTOSQTDE '+
                'left join PRODUTOS on PRQ_PRODUTO=PRO_CODIGO '+
                'left join FAMILIAS on PRO_FAMILIA=FAM_CODIGO '+
                'left join FORNECEDORES on PRO_FORNECEDOR=FOR_CODIGO '+
                'left join GRUPOS on PRO_GRUPO=GRU_CODIGO '+
                'left join MARCAS on PRO_MARCA=MAR_CODIGO '+
                'where PRO_DTCADASTRO between :datainicial and :datafinal and PRQ_ALMOXARIFADO='+QuotedStr(Edit5.Text)+' and (PRQ_QUANTIDADE<PRO_ESTOQUEMAX and PRO_ESTOQUEMAX<>0) '+Where+' '+
                'order by FAM_DESCRICAO, GRU_DESCRICAO, PRO_NOME') else
              FormProdutosFast.QY01.SQL.Add(
                'select PRO_CODIGO, PRO_DTCADASTRO, PRO_ESTOQUEATUAL, PRO_ESTOQUEMAX, PRO_ESTOQUEMIN, PRO_FAMILIA, PRO_FORNECEDOR, '+
                'PRO_GRUPO, PRO_LOCALIZACAO, PRO_MARCA, PRO_NOME, PRO_PRECOVENDA, PRO_UNIDADE, FAM_DESCRICAO, FOR_NOME, GRU_DESCRICAO, MAR_DESCRICAO from PRODUTOS '+
                'left join FAMILIAS on PRO_FAMILIA=FAM_CODIGO '+
                'left join FORNECEDORES on PRO_FORNECEDOR=FOR_CODIGO '+
                'left join GRUPOS on PRO_GRUPO=GRU_CODIGO '+
                'left join MARCAS on PRO_MARCA=MAR_CODIGO '+
                'where PRO_DTCADASTRO between :datainicial and :datafinal and (PRO_ESTOQUEATUAL<PRO_ESTOQUEMAX and PRO_ESTOQUEMAX<>0) '+Where+' '+
                'order by FAM_DESCRICAO, GRU_DESCRICAO, PRO_NOME');
              FormProdutosFast.QY01.ParamByName('datainicial').AsDate:=StrToDate(MaskEdit1.Text,FS);
              FormProdutosFast.QY01.ParamByName('datafinal').AsDate:=StrToDate(MaskEdit2.Text,FS);
              FormProdutosFast.QY01.Open;
              FormProdutosFast.frxReport1.Variables['TITULO']:=QuotedStr('Produtos com quantidade abaixo da máxima');
              FormProdutosFast.frxReport1.Variables['USUARIO']:=QuotedStr(Apelido);
              FormProdutosFast.frxReport1.Variables['HEADER1']:=QuotedStr(DM.TBEmpresaEMP_NOME.Value);
              FormProdutosFast.frxReport1.Variables['HEADER2']:=QuotedStr(DM.TBEmpresaEMP_FONE1.Value+' - '+DM.TBEmpresaEMP_EMAIL.Value);
              FormProdutosFast.frxReport1.Variables['HEADER3']:=QuotedStr(DM.TBEmpresaEMP_CNPJ.Value);
              FormProdutosFast.frxReport1.Variables['DATAINICIAL']:=QuotedStr(MaskEdit1.Text);
              FormProdutosFast.frxReport1.Variables['DATAFINAL']:=QuotedStr(MaskEdit2.Text);
              FormProdutosFast.frxReport1.Variables['STATUS']:=QuotedStr(ComboBox1.Text);
              FormProdutosFast.frxReport1.Variables['TIPO']:=QuotedStr(ComboBox4.Text);
              FormProdutosFast.frxReport1.Variables['COMPOSTO']:=QuotedStr(ComboBox3.Text);
              FormProdutosFast.frxReport1.Variables['ALM_CODIGO']:=QuotedStr(Edit5.Text);
              FormProdutosFast.frxReport1.Variables['ALM_DESCRICAO']:=QuotedStr(Edit6.Text);
              FormProdutosFast.frxReport1.Variables['FAM_CODIGO']:=QuotedStr(Edit13.Text);
              FormProdutosFast.frxReport1.Variables['FAM_DESCRICAO']:=QuotedStr(Edit14.Text);
              FormProdutosFast.frxReport1.Variables['GRU_CODIGO']:=QuotedStr(Edit3.Text);
              FormProdutosFast.frxReport1.Variables['GRU_DESCRICAO']:=QuotedStr(Edit4.Text);
              FormProdutosFast.frxReport1.Variables['MAR_CODIGO']:=QuotedStr(Edit7.Text);
              FormProdutosFast.frxReport1.Variables['MAR_DESCRICAO']:=QuotedStr(Edit8.Text);
              FormProdutosFast.frxReport1.Variables['FOR_CODIGO']:=QuotedStr(Edit11.Text);
              FormProdutosFast.frxReport1.Variables['FOR_NOME']:=QuotedStr(Edit12.Text);
              FormProdutosFast.frxReport1.Variables['UNI_CODIGO']:=QuotedStr(Edit9.Text);
              FormProdutosFast.frxReport1.Variables['UNI_DESCRICAO']:=QuotedStr(Edit10.Text);
              PDF:=ExportarFast(DM,FormProdutosFast.frxReport1,FormProdutosFast);
              FormProdutosFast.Free;
              FormProdutosFast:=nil;
              {$ENDREGION}
            end;
        07: begin
              {$REGION 'Produtos com quantidade negativa.'}
              //if Edit6.Text <>'' then Where:=Where+' and PRQ_ALMOXARIFADO='+QuotedStr(Edit5.Text);
              if Edit14.Text<>'' then Where:=Where+' and PRO_FAMILIA='+QuotedStr(Edit13.Text);
              if Edit4.Text <>'' then Where:=Where+' and PRO_GRUPO='+QuotedStr(Edit3.Text);
              if Edit8.Text <>'' then Where:=Where+' and PRO_MARCA='+QuotedStr(Edit7.Text);
              if Edit12.Text<>'' then Where:=Where+' and PRO_FORNECEDOR='+QuotedStr(Edit11.Text);
              if Edit10.Text<>'' then Where:=Where+' and PRO_UNIDADE='+QuotedStr(Edit9.Text);
              if ComboBox1.Text='ATIVOS' then Where:=Where+' and PRO_STATUS=''A''' else
              if ComboBox1.Text='INATIVOS' then Where:=Where+' and PRO_STATUS=''I''';
              if ComboBox4.Text='PRODUTO' then Where:=Where+' and PRO_TIPO=''P''' else
              if ComboBox4.Text='SERVIÇO' then Where:=Where+' and PRO_TIPO=''S''';
              if ComboBox3.Text='SIM' then Where:=Where+' and PRO_COMPOSTO=''S''' else
              if ComboBox3.Text='NAO' then Where:=Where+' and PRO_COMPOSTO=''N''';
              FormProdutosFast:=CriarFormProdutosFast(DM);
              FormProdutosFast.QY01.Close;
              FormProdutosFast.QY01.SQL.Clear;
              if Edit6.Text<>'' then //almoxarifado.
              FormProdutosFast.QY01.SQL.Add(
                'select PRO_CODIGO, PRO_DTCADASTRO, PRO_ESTOQUEATUAL, PRO_ESTOQUEMAX, PRO_ESTOQUEMIN, PRO_FAMILIA, PRO_FORNECEDOR, '+
                'PRO_GRUPO, PRO_LOCALIZACAO, PRO_MARCA, PRO_NOME, PRO_PRECOVENDA, PRO_UNIDADE, FAM_DESCRICAO, FOR_NOME, GRU_DESCRICAO, MAR_DESCRICAO from PRODUTOSQTDE '+
                'left join PRODUTOS on PRQ_PRODUTO=PRO_CODIGO '+
                'left join FAMILIAS on PRO_FAMILIA=FAM_CODIGO '+
                'left join FORNECEDORES on PRO_FORNECEDOR=FOR_CODIGO '+
                'left join GRUPOS on PRO_GRUPO=GRU_CODIGO '+
                'left join MARCAS on PRO_MARCA=MAR_CODIGO '+
                'where PRO_DTCADASTRO between :datainicial and :datafinal and PRQ_ALMOXARIFADO='+QuotedStr(Edit5.Text)+' and PRQ_QUANTIDADE<0 '+Where+' '+
                'order by FAM_DESCRICAO, GRU_DESCRICAO, PRO_NOME') else
              FormProdutosFast.QY01.SQL.Add(
                'select PRO_CODIGO, PRO_DTCADASTRO, PRO_ESTOQUEATUAL, PRO_ESTOQUEMAX, PRO_ESTOQUEMIN, PRO_FAMILIA, PRO_FORNECEDOR, '+
                'PRO_GRUPO, PRO_LOCALIZACAO, PRO_MARCA, PRO_NOME, PRO_PRECOVENDA, PRO_UNIDADE, FAM_DESCRICAO, FOR_NOME, GRU_DESCRICAO, MAR_DESCRICAO from PRODUTOS '+
                'left join FAMILIAS on PRO_FAMILIA=FAM_CODIGO '+
                'left join FORNECEDORES on PRO_FORNECEDOR=FOR_CODIGO '+
                'left join GRUPOS on PRO_GRUPO=GRU_CODIGO '+
                'left join MARCAS on PRO_MARCA=MAR_CODIGO '+
                'where PRO_DTCADASTRO between :datainicial and :datafinal and PRO_ESTOQUEATUAL<0 '+Where+' '+
                'order by FAM_DESCRICAO, GRU_DESCRICAO, PRO_NOME');
              FormProdutosFast.QY01.ParamByName('datainicial').AsDate:=StrToDate(MaskEdit1.Text,FS);
              FormProdutosFast.QY01.ParamByName('datafinal').AsDate:=StrToDate(MaskEdit2.Text,FS);
              FormProdutosFast.QY01.Open;
              FormProdutosFast.frxReport1.Variables['TITULO']:=QuotedStr('Produtos com quantidade negativa');
              FormProdutosFast.frxReport1.Variables['USUARIO']:=QuotedStr(Apelido);
              FormProdutosFast.frxReport1.Variables['HEADER1']:=QuotedStr(DM.TBEmpresaEMP_NOME.Value);
              FormProdutosFast.frxReport1.Variables['HEADER2']:=QuotedStr(DM.TBEmpresaEMP_FONE1.Value+' - '+DM.TBEmpresaEMP_EMAIL.Value);
              FormProdutosFast.frxReport1.Variables['HEADER3']:=QuotedStr(DM.TBEmpresaEMP_CNPJ.Value);
              FormProdutosFast.frxReport1.Variables['DATAINICIAL']:=QuotedStr(MaskEdit1.Text);
              FormProdutosFast.frxReport1.Variables['DATAFINAL']:=QuotedStr(MaskEdit2.Text);
              FormProdutosFast.frxReport1.Variables['STATUS']:=QuotedStr(ComboBox1.Text);
              FormProdutosFast.frxReport1.Variables['TIPO']:=QuotedStr(ComboBox4.Text);
              FormProdutosFast.frxReport1.Variables['COMPOSTO']:=QuotedStr(ComboBox3.Text);
              FormProdutosFast.frxReport1.Variables['ALM_CODIGO']:=QuotedStr(Edit5.Text);
              FormProdutosFast.frxReport1.Variables['ALM_DESCRICAO']:=QuotedStr(Edit6.Text);
              FormProdutosFast.frxReport1.Variables['FAM_CODIGO']:=QuotedStr(Edit13.Text);
              FormProdutosFast.frxReport1.Variables['FAM_DESCRICAO']:=QuotedStr(Edit14.Text);
              FormProdutosFast.frxReport1.Variables['GRU_CODIGO']:=QuotedStr(Edit3.Text);
              FormProdutosFast.frxReport1.Variables['GRU_DESCRICAO']:=QuotedStr(Edit4.Text);
              FormProdutosFast.frxReport1.Variables['MAR_CODIGO']:=QuotedStr(Edit7.Text);
              FormProdutosFast.frxReport1.Variables['MAR_DESCRICAO']:=QuotedStr(Edit8.Text);
              FormProdutosFast.frxReport1.Variables['FOR_CODIGO']:=QuotedStr(Edit11.Text);
              FormProdutosFast.frxReport1.Variables['FOR_NOME']:=QuotedStr(Edit12.Text);
              FormProdutosFast.frxReport1.Variables['UNI_CODIGO']:=QuotedStr(Edit9.Text);
              FormProdutosFast.frxReport1.Variables['UNI_DESCRICAO']:=QuotedStr(Edit10.Text);
              PDF:=ExportarFast(DM,FormProdutosFast.frxReport1,FormProdutosFast);
              FormProdutosFast.Free;
              FormProdutosFast:=nil;
              {$ENDREGION}
            end;
        08: begin
              {$REGION 'Produtos com quantidade negativa ou zerada.'}
              //if Edit6.Text <>'' then Where:=Where+' and PRQ_ALMOXARIFADO='+QuotedStr(Edit5.Text);
              if Edit14.Text<>'' then Where:=Where+' and PRO_FAMILIA='+QuotedStr(Edit13.Text);
              if Edit4.Text <>'' then Where:=Where+' and PRO_GRUPO='+QuotedStr(Edit3.Text);
              if Edit8.Text <>'' then Where:=Where+' and PRO_MARCA='+QuotedStr(Edit7.Text);
              if Edit12.Text<>'' then Where:=Where+' and PRO_FORNECEDOR='+QuotedStr(Edit11.Text);
              if Edit10.Text<>'' then Where:=Where+' and PRO_UNIDADE='+QuotedStr(Edit9.Text);
              if ComboBox1.Text='ATIVOS' then Where:=Where+' and PRO_STATUS=''A''' else
              if ComboBox1.Text='INATIVOS' then Where:=Where+' and PRO_STATUS=''I''';
              if ComboBox4.Text='PRODUTO' then Where:=Where+' and PRO_TIPO=''P''' else
              if ComboBox4.Text='SERVIÇO' then Where:=Where+' and PRO_TIPO=''S''';
              if ComboBox3.Text='SIM' then Where:=Where+' and PRO_COMPOSTO=''S''' else
              if ComboBox3.Text='NAO' then Where:=Where+' and PRO_COMPOSTO=''N''';
              FormProdutosFast:=CriarFormProdutosFast(DM);
              FormProdutosFast.QY01.Close;
              FormProdutosFast.QY01.SQL.Clear;
              if Edit6.Text<>'' then //almoxarifado.
              FormProdutosFast.QY01.SQL.Add(
                'select PRO_CODIGO, PRO_DTCADASTRO, PRO_ESTOQUEATUAL, PRO_ESTOQUEMAX, PRO_ESTOQUEMIN, PRO_FAMILIA, PRO_FORNECEDOR, '+
                'PRO_GRUPO, PRO_LOCALIZACAO, PRO_MARCA, PRO_NOME, PRO_PRECOVENDA, PRO_UNIDADE, FAM_DESCRICAO, FOR_NOME, GRU_DESCRICAO, MAR_DESCRICAO from PRODUTOSQTDE '+
                'left join PRODUTOS on PRQ_PRODUTO=PRO_CODIGO '+
                'left join FAMILIAS on PRO_FAMILIA=FAM_CODIGO '+
                'left join FORNECEDORES on PRO_FORNECEDOR=FOR_CODIGO '+
                'left join GRUPOS on PRO_GRUPO=GRU_CODIGO '+
                'left join MARCAS on PRO_MARCA=MAR_CODIGO '+
                'where PRO_DTCADASTRO between :datainicial and :datafinal and PRQ_ALMOXARIFADO='+QuotedStr(Edit5.Text)+' and PRQ_QUANTIDADE<=0 '+Where+' '+
                'order by FAM_DESCRICAO, GRU_DESCRICAO, PRO_NOME') else
              FormProdutosFast.QY01.SQL.Add(
                'select PRO_CODIGO, PRO_DTCADASTRO, PRO_ESTOQUEATUAL, PRO_ESTOQUEMAX, PRO_ESTOQUEMIN, PRO_FAMILIA, PRO_FORNECEDOR, '+
                'PRO_GRUPO, PRO_LOCALIZACAO, PRO_MARCA, PRO_NOME, PRO_PRECOVENDA, PRO_UNIDADE, FAM_DESCRICAO, FOR_NOME, GRU_DESCRICAO, MAR_DESCRICAO from PRODUTOS '+
                'left join FAMILIAS on PRO_FAMILIA=FAM_CODIGO '+
                'left join FORNECEDORES on PRO_FORNECEDOR=FOR_CODIGO '+
                'left join GRUPOS on PRO_GRUPO=GRU_CODIGO '+
                'left join MARCAS on PRO_MARCA=MAR_CODIGO '+
                'where PRO_DTCADASTRO between :datainicial and :datafinal and PRO_ESTOQUEATUAL<=0 '+Where+' '+
                'order by FAM_DESCRICAO, GRU_DESCRICAO, PRO_NOME');
              FormProdutosFast.QY01.ParamByName('datainicial').AsDate:=StrToDate(MaskEdit1.Text,FS);
              FormProdutosFast.QY01.ParamByName('datafinal').AsDate:=StrToDate(MaskEdit2.Text,FS);
              FormProdutosFast.QY01.Open;
              FormProdutosFast.frxReport1.Variables['TITULO']:=QuotedStr('Produtos com quantidade negativa ou zerada');
              FormProdutosFast.frxReport1.Variables['USUARIO']:=QuotedStr(Apelido);
              FormProdutosFast.frxReport1.Variables['HEADER1']:=QuotedStr(DM.TBEmpresaEMP_NOME.Value);
              FormProdutosFast.frxReport1.Variables['HEADER2']:=QuotedStr(DM.TBEmpresaEMP_FONE1.Value+' - '+DM.TBEmpresaEMP_EMAIL.Value);
              FormProdutosFast.frxReport1.Variables['HEADER3']:=QuotedStr(DM.TBEmpresaEMP_CNPJ.Value);
              FormProdutosFast.frxReport1.Variables['DATAINICIAL']:=QuotedStr(MaskEdit1.Text);
              FormProdutosFast.frxReport1.Variables['DATAFINAL']:=QuotedStr(MaskEdit2.Text);
              FormProdutosFast.frxReport1.Variables['STATUS']:=QuotedStr(ComboBox1.Text);
              FormProdutosFast.frxReport1.Variables['TIPO']:=QuotedStr(ComboBox4.Text);
              FormProdutosFast.frxReport1.Variables['COMPOSTO']:=QuotedStr(ComboBox3.Text);
              FormProdutosFast.frxReport1.Variables['ALM_CODIGO']:=QuotedStr(Edit5.Text);
              FormProdutosFast.frxReport1.Variables['ALM_DESCRICAO']:=QuotedStr(Edit6.Text);
              FormProdutosFast.frxReport1.Variables['FAM_CODIGO']:=QuotedStr(Edit13.Text);
              FormProdutosFast.frxReport1.Variables['FAM_DESCRICAO']:=QuotedStr(Edit14.Text);
              FormProdutosFast.frxReport1.Variables['GRU_CODIGO']:=QuotedStr(Edit3.Text);
              FormProdutosFast.frxReport1.Variables['GRU_DESCRICAO']:=QuotedStr(Edit4.Text);
              FormProdutosFast.frxReport1.Variables['MAR_CODIGO']:=QuotedStr(Edit7.Text);
              FormProdutosFast.frxReport1.Variables['MAR_DESCRICAO']:=QuotedStr(Edit8.Text);
              FormProdutosFast.frxReport1.Variables['FOR_CODIGO']:=QuotedStr(Edit11.Text);
              FormProdutosFast.frxReport1.Variables['FOR_NOME']:=QuotedStr(Edit12.Text);
              FormProdutosFast.frxReport1.Variables['UNI_CODIGO']:=QuotedStr(Edit9.Text);
              FormProdutosFast.frxReport1.Variables['UNI_DESCRICAO']:=QuotedStr(Edit10.Text);
              PDF:=ExportarFast(DM,FormProdutosFast.frxReport1,FormProdutosFast);
              FormProdutosFast.Free;
              FormProdutosFast:=nil;
              {$ENDREGION}
            end;
        09: begin
              {$REGION 'Produtos com quantidade diferente de zero.'}
              //if Edit6.Text <>'' then Where:=Where+' and PRQ_ALMOXARIFADO='+QuotedStr(Edit5.Text);
              if Edit14.Text<>'' then Where:=Where+' and PRO_FAMILIA='+QuotedStr(Edit13.Text);
              if Edit4.Text <>'' then Where:=Where+' and PRO_GRUPO='+QuotedStr(Edit3.Text);
              if Edit8.Text <>'' then Where:=Where+' and PRO_MARCA='+QuotedStr(Edit7.Text);
              if Edit12.Text<>'' then Where:=Where+' and PRO_FORNECEDOR='+QuotedStr(Edit11.Text);
              if Edit10.Text<>'' then Where:=Where+' and PRO_UNIDADE='+QuotedStr(Edit9.Text);
              if ComboBox1.Text='ATIVOS' then Where:=Where+' and PRO_STATUS=''A''' else
              if ComboBox1.Text='INATIVOS' then Where:=Where+' and PRO_STATUS=''I''';
              if ComboBox4.Text='PRODUTO' then Where:=Where+' and PRO_TIPO=''P''' else
              if ComboBox4.Text='SERVIÇO' then Where:=Where+' and PRO_TIPO=''S''';
              if ComboBox3.Text='SIM' then Where:=Where+' and PRO_COMPOSTO=''S''' else
              if ComboBox3.Text='NAO' then Where:=Where+' and PRO_COMPOSTO=''N''';
              FormProdutosFast:=CriarFormProdutosFast(DM);
              FormProdutosFast.QY01.Close;
              FormProdutosFast.QY01.SQL.Clear;
              if Edit6.Text<>'' then //almoxarifado.
              FormProdutosFast.QY01.SQL.Add(
                'select PRO_CODIGO, PRO_DTCADASTRO, PRO_ESTOQUEATUAL, PRO_ESTOQUEMAX, PRO_ESTOQUEMIN, PRO_FAMILIA, PRO_FORNECEDOR, '+
                'PRO_GRUPO, PRO_LOCALIZACAO, PRO_MARCA, PRO_NOME, PRO_PRECOVENDA, PRO_UNIDADE, FAM_DESCRICAO, FOR_NOME, GRU_DESCRICAO, MAR_DESCRICAO from PRODUTOSQTDE '+
                'left join PRODUTOS on PRQ_PRODUTO=PRO_CODIGO '+
                'left join FAMILIAS on PRO_FAMILIA=FAM_CODIGO '+
                'left join FORNECEDORES on PRO_FORNECEDOR=FOR_CODIGO '+
                'left join GRUPOS on PRO_GRUPO=GRU_CODIGO '+
                'left join MARCAS on PRO_MARCA=MAR_CODIGO '+
                'where PRO_DTCADASTRO between :datainicial and :datafinal and PRQ_ALMOXARIFADO='+QuotedStr(Edit5.Text)+' and PRQ_QUANTIDADE<>0 '+Where+' '+
                'order by FAM_DESCRICAO, GRU_DESCRICAO, PRO_NOME') else
              FormProdutosFast.QY01.SQL.Add(
                'select PRO_CODIGO, PRO_DTCADASTRO, PRO_ESTOQUEATUAL, PRO_ESTOQUEMAX, PRO_ESTOQUEMIN, PRO_FAMILIA, PRO_FORNECEDOR, '+
                'PRO_GRUPO, PRO_LOCALIZACAO, PRO_MARCA, PRO_NOME, PRO_PRECOVENDA, PRO_UNIDADE, FAM_DESCRICAO, FOR_NOME, GRU_DESCRICAO, MAR_DESCRICAO from PRODUTOS '+
                'left join FAMILIAS on PRO_FAMILIA=FAM_CODIGO '+
                'left join FORNECEDORES on PRO_FORNECEDOR=FOR_CODIGO '+
                'left join GRUPOS on PRO_GRUPO=GRU_CODIGO '+
                'left join MARCAS on PRO_MARCA=MAR_CODIGO '+
                'where PRO_DTCADASTRO between :datainicial and :datafinal and PRO_ESTOQUEATUAL<>0 '+Where+' '+
                'order by FAM_DESCRICAO, GRU_DESCRICAO, PRO_NOME');
              FormProdutosFast.QY01.ParamByName('datainicial').AsDate:=StrToDate(MaskEdit1.Text,FS);
              FormProdutosFast.QY01.ParamByName('datafinal').AsDate:=StrToDate(MaskEdit2.Text,FS);
              FormProdutosFast.QY01.Open;
              FormProdutosFast.frxReport1.Variables['TITULO']:=QuotedStr('Produtos com quantidade diferente de zero');
              FormProdutosFast.frxReport1.Variables['USUARIO']:=QuotedStr(Apelido);
              FormProdutosFast.frxReport1.Variables['HEADER1']:=QuotedStr(DM.TBEmpresaEMP_NOME.Value);
              FormProdutosFast.frxReport1.Variables['HEADER2']:=QuotedStr(DM.TBEmpresaEMP_FONE1.Value+' - '+DM.TBEmpresaEMP_EMAIL.Value);
              FormProdutosFast.frxReport1.Variables['HEADER3']:=QuotedStr(DM.TBEmpresaEMP_CNPJ.Value);
              FormProdutosFast.frxReport1.Variables['DATAINICIAL']:=QuotedStr(MaskEdit1.Text);
              FormProdutosFast.frxReport1.Variables['DATAFINAL']:=QuotedStr(MaskEdit2.Text);
              FormProdutosFast.frxReport1.Variables['STATUS']:=QuotedStr(ComboBox1.Text);
              FormProdutosFast.frxReport1.Variables['TIPO']:=QuotedStr(ComboBox4.Text);
              FormProdutosFast.frxReport1.Variables['COMPOSTO']:=QuotedStr(ComboBox3.Text);
              FormProdutosFast.frxReport1.Variables['ALM_CODIGO']:=QuotedStr(Edit5.Text);
              FormProdutosFast.frxReport1.Variables['ALM_DESCRICAO']:=QuotedStr(Edit6.Text);
              FormProdutosFast.frxReport1.Variables['FAM_CODIGO']:=QuotedStr(Edit13.Text);
              FormProdutosFast.frxReport1.Variables['FAM_DESCRICAO']:=QuotedStr(Edit14.Text);
              FormProdutosFast.frxReport1.Variables['GRU_CODIGO']:=QuotedStr(Edit3.Text);
              FormProdutosFast.frxReport1.Variables['GRU_DESCRICAO']:=QuotedStr(Edit4.Text);
              FormProdutosFast.frxReport1.Variables['MAR_CODIGO']:=QuotedStr(Edit7.Text);
              FormProdutosFast.frxReport1.Variables['MAR_DESCRICAO']:=QuotedStr(Edit8.Text);
              FormProdutosFast.frxReport1.Variables['FOR_CODIGO']:=QuotedStr(Edit11.Text);
              FormProdutosFast.frxReport1.Variables['FOR_NOME']:=QuotedStr(Edit12.Text);
              FormProdutosFast.frxReport1.Variables['UNI_CODIGO']:=QuotedStr(Edit9.Text);
              FormProdutosFast.frxReport1.Variables['UNI_DESCRICAO']:=QuotedStr(Edit10.Text);
              PDF:=ExportarFast(DM,FormProdutosFast.frxReport1,FormProdutosFast);
              FormProdutosFast.Free;
              FormProdutosFast:=nil;
              {$ENDREGION}
            end;
        10: begin
              {$REGION 'Produtos com quantidade diferente da soma dos almoxarifados.'}
              if Edit14.Text<>'' then Where:=Where+' and PRO_FAMILIA='+QuotedStr(Edit13.Text);
              if Edit4.Text <>'' then Where:=Where+' and PRO_GRUPO='+QuotedStr(Edit3.Text);
              if Edit8.Text <>'' then Where:=Where+' and PRO_MARCA='+QuotedStr(Edit7.Text);
              if Edit12.Text<>'' then Where:=Where+' and PRO_FORNECEDOR='+QuotedStr(Edit11.Text);
              if Edit10.Text<>'' then Where:=Where+' and PRO_UNIDADE='+QuotedStr(Edit9.Text);
              if ComboBox1.Text='ATIVOS' then Where:=Where+' and PRO_STATUS=''A''' else
              if ComboBox1.Text='INATIVOS' then Where:=Where+' and PRO_STATUS=''I''';
              if ComboBox4.Text='PRODUTO' then Where:=Where+' and PRO_TIPO=''P''' else
              if ComboBox4.Text='SERVIÇO' then Where:=Where+' and PRO_TIPO=''S''';
              FormProdutosFast:=CriarFormProdutosFast(DM);
              FormProdutosFast.QY06.Close;
              FormProdutosFast.QY06.SQL.Clear;
              FormProdutosFast.QY06.SQL.Add(
                'select PRQ_PRODUTO, sum(PRQ_QUANTIDADE) as TOTALALMOXARIFADOS, PRO_ESTOQUEATUAL, PRO_NOME from PRODUTOSQTDE '+
                'left join PRODUTOS on PRQ_PRODUTO=PRO_CODIGO '+
                'where PRO_DTCADASTRO between :datainicial and :datafinal '+Where+' '+
                'group by PRQ_PRODUTO, PRO_ESTOQUEATUAL, PRO_NOME '+
                'having sum(PRQ_QUANTIDADE)<>PRO_ESTOQUEATUAL '+
                'order by PRO_NOME');
              FormProdutosFast.QY06.ParamByName('datainicial').AsDate:=StrToDate(MaskEdit1.Text,FS);
              FormProdutosFast.QY06.ParamByName('datafinal').AsDate:=StrToDate(MaskEdit2.Text,FS);
              FormProdutosFast.QY06.Open;
              FormProdutosFast.frxReport6.Variables['TITULO']:=QuotedStr('Produtos com quantidade diferente da soma dos almoxarifados.');
              FormProdutosFast.frxReport6.Variables['USUARIO']:=QuotedStr(Apelido);
              FormProdutosFast.frxReport6.Variables['HEADER1']:=QuotedStr(DM.TBEmpresaEMP_NOME.Value);
              FormProdutosFast.frxReport6.Variables['HEADER2']:=QuotedStr(DM.TBEmpresaEMP_FONE1.Value+' - '+DM.TBEmpresaEMP_EMAIL.Value);
              FormProdutosFast.frxReport6.Variables['HEADER3']:=QuotedStr(DM.TBEmpresaEMP_CNPJ.Value);
              FormProdutosFast.frxReport6.Variables['DATAINICIAL']:=QuotedStr(MaskEdit1.Text);
              FormProdutosFast.frxReport6.Variables['DATAFINAL']:=QuotedStr(MaskEdit2.Text);
              FormProdutosFast.frxReport6.Variables['STATUS']:=QuotedStr(ComboBox1.Text);
              FormProdutosFast.frxReport6.Variables['TIPO']:=QuotedStr(ComboBox4.Text);
              FormProdutosFast.frxReport6.Variables['FAM_CODIGO']:=QuotedStr(Edit13.Text);
              FormProdutosFast.frxReport6.Variables['FAM_DESCRICAO']:=QuotedStr(Edit14.Text);
              FormProdutosFast.frxReport6.Variables['GRU_CODIGO']:=QuotedStr(Edit3.Text);
              FormProdutosFast.frxReport6.Variables['GRU_DESCRICAO']:=QuotedStr(Edit4.Text);
              FormProdutosFast.frxReport6.Variables['MAR_CODIGO']:=QuotedStr(Edit7.Text);
              FormProdutosFast.frxReport6.Variables['MAR_DESCRICAO']:=QuotedStr(Edit8.Text);
              FormProdutosFast.frxReport6.Variables['FOR_CODIGO']:=QuotedStr(Edit11.Text);
              FormProdutosFast.frxReport6.Variables['FOR_NOME']:=QuotedStr(Edit12.Text);
              FormProdutosFast.frxReport6.Variables['UNI_CODIGO']:=QuotedStr(Edit9.Text);
              FormProdutosFast.frxReport6.Variables['UNI_DESCRICAO']:=QuotedStr(Edit10.Text);
              PDF:=ExportarFast(DM,FormProdutosFast.frxReport6,FormProdutosFast);
              FormProdutosFast.Free;
              FormProdutosFast:=nil;
              {$ENDREGION}
            end;
        11: begin
              {$REGION 'Produtos com preço de custo zerado ou negativo.'}
              if Edit14.Text<>'' then Where:=Where+' and PRO_FAMILIA='+QuotedStr(Edit13.Text);
              if Edit4.Text <>'' then Where:=Where+' and PRO_GRUPO='+QuotedStr(Edit3.Text);
              if Edit8.Text <>'' then Where:=Where+' and PRO_MARCA='+QuotedStr(Edit7.Text);
              if Edit12.Text<>'' then Where:=Where+' and PRO_FORNECEDOR='+QuotedStr(Edit11.Text);
              if Edit10.Text<>'' then Where:=Where+' and PRO_UNIDADE='+QuotedStr(Edit9.Text);
              if ComboBox1.Text='ATIVOS' then Where:=Where+' and PRO_STATUS=''A''' else
              if ComboBox1.Text='INATIVOS' then Where:=Where+' and PRO_STATUS=''I''';
              if ComboBox4.Text='PRODUTO' then Where:=Where+' and PRO_TIPO=''P''' else
              if ComboBox4.Text='SERVIÇO' then Where:=Where+' and PRO_TIPO=''S''';
              FormProdutosFast:=CriarFormProdutosFast(DM);
              FormProdutosFast.QY07.Close;
              FormProdutosFast.QY07.SQL.Clear;
              FormProdutosFast.QY07.SQL.Add(
                'select PRO_CODIGO, PRO_GRUPO, PRO_NOME, PRO_PRECOCUSTO, PRO_PRECOCUSTOCOMP, PRO_PRECOVENDA, GRU_DESCRICAO from PRODUTOS '+
                'left join GRUPOS on PRO_GRUPO=GRU_CODIGO '+
                'where PRO_DTCADASTRO between :datainicial and :datafinal and (PRO_PRECOCUSTO <= 0) '+Where+' '+
                'order by GRU_DESCRICAO, PRO_NOME');
              FormProdutosFast.QY07.ParamByName('datainicial').AsDate:=StrToDate(MaskEdit1.Text,FS);
              FormProdutosFast.QY07.ParamByName('datafinal').AsDate:=StrToDate(MaskEdit2.Text,FS);
              FormProdutosFast.QY07.Open;
              FormProdutosFast.frxReport7.Variables['TITULO']:=QuotedStr('Produtos com preço de custo zerado ou negativo.');
              FormProdutosFast.frxReport7.Variables['USUARIO']:=QuotedStr(Apelido);
              FormProdutosFast.frxReport7.Variables['HEADER1']:=QuotedStr(DM.TBEmpresaEMP_NOME.Value);
              FormProdutosFast.frxReport7.Variables['HEADER2']:=QuotedStr(DM.TBEmpresaEMP_FONE1.Value+' - '+DM.TBEmpresaEMP_EMAIL.Value);
              FormProdutosFast.frxReport7.Variables['HEADER3']:=QuotedStr(DM.TBEmpresaEMP_CNPJ.Value);
              FormProdutosFast.frxReport7.Variables['DATAINICIAL']:=QuotedStr(MaskEdit1.Text);
              FormProdutosFast.frxReport7.Variables['DATAFINAL']:=QuotedStr(MaskEdit2.Text);
              FormProdutosFast.frxReport7.Variables['STATUS']:=QuotedStr(ComboBox1.Text);
              FormProdutosFast.frxReport7.Variables['TIPO']:=QuotedStr(ComboBox4.Text);
              FormProdutosFast.frxReport7.Variables['FAM_CODIGO']:=QuotedStr(Edit13.Text);
              FormProdutosFast.frxReport7.Variables['FAM_DESCRICAO']:=QuotedStr(Edit14.Text);
              FormProdutosFast.frxReport7.Variables['GRU_CODIGO']:=QuotedStr(Edit3.Text);
              FormProdutosFast.frxReport7.Variables['GRU_DESCRICAO']:=QuotedStr(Edit4.Text);
              FormProdutosFast.frxReport7.Variables['MAR_CODIGO']:=QuotedStr(Edit7.Text);
              FormProdutosFast.frxReport7.Variables['MAR_DESCRICAO']:=QuotedStr(Edit8.Text);
              FormProdutosFast.frxReport7.Variables['FOR_CODIGO']:=QuotedStr(Edit11.Text);
              FormProdutosFast.frxReport7.Variables['FOR_NOME']:=QuotedStr(Edit12.Text);
              FormProdutosFast.frxReport7.Variables['UNI_CODIGO']:=QuotedStr(Edit9.Text);
              FormProdutosFast.frxReport7.Variables['UNI_DESCRICAO']:=QuotedStr(Edit10.Text);
              PDF:=ExportarFast(DM,FormProdutosFast.frxReport7,FormProdutosFast);
              FormProdutosFast.Free;
              FormProdutosFast:=nil;
              {$ENDREGION}
            end;
        12: begin
              {$REGION 'Produtos com códigos de fornecedores'}
              if Edit14.Text<>'' then Where:=Where+' and PRO_FAMILIA='+QuotedStr(Edit13.Text);
              if Edit4.Text <>'' then Where:=Where+' and PRO_GRUPO='+QuotedStr(Edit3.Text);
              if Edit8.Text <>'' then Where:=Where+' and PRO_MARCA='+QuotedStr(Edit7.Text);
              if Edit12.Text<>'' then Where:=Where+' and PCO_FORNECEDOR='+QuotedStr(Edit11.Text);
              if Edit10.Text<>'' then Where:=Where+' and PRO_UNIDADE='+QuotedStr(Edit9.Text);
              if ComboBox1.Text='ATIVOS' then Where:=Where+' and PRO_STATUS=''A''' else
              if ComboBox1.Text='INATIVOS' then Where:=Where+' and PRO_STATUS=''I''';
              if ComboBox4.Text='PRODUTO' then Where:=Where+' and PRO_TIPO=''P''' else
              if ComboBox4.Text='SERVIÇO' then Where:=Where+' and PRO_TIPO=''S''';
              FormProdutosFast:=CriarFormProdutosFast(DM);
              FormProdutosFast.QY04.Close;
              FormProdutosFast.QY04.SQL.Clear;
              FormProdutosFast.QY04.SQL.Add(
                'select PRO_CODIGO, PRO_GRUPO, PRO_NOME, PRO_PRECOVENDA, FOR_NOME, GRU_DESCRICAO, PCO_FORNECEDOR, PCO_CODIGOFORNECEDOR from PRODUTOSCODIGOS '+
                'left join PRODUTOS on PCO_PRODUTO=PRO_CODIGO '+
                'left join FORNECEDORES on PCO_FORNECEDOR=FOR_CODIGO '+
                'left join GRUPOS on PRO_GRUPO=GRU_CODIGO '+
                'where PRO_DTCADASTRO between :datainicial and :datafinal '+Where+' '+
                'order by GRU_DESCRICAO, PRO_NOME, FOR_NOME');
              FormProdutosFast.QY04.ParamByName('datainicial').AsDate:=StrToDate(MaskEdit1.Text,FS);
              FormProdutosFast.QY04.ParamByName('datafinal').AsDate:=StrToDate(MaskEdit2.Text,FS);
              FormProdutosFast.QY04.Open;
              FormProdutosFast.frxReport4.Variables['TITULO']:=QuotedStr('Produtos com códigos de fornecedores.');
              FormProdutosFast.frxReport4.Variables['USUARIO']:=QuotedStr(Apelido);
              FormProdutosFast.frxReport4.Variables['HEADER1']:=QuotedStr(DM.TBEmpresaEMP_NOME.Value);
              FormProdutosFast.frxReport4.Variables['HEADER2']:=QuotedStr(DM.TBEmpresaEMP_FONE1.Value+' - '+DM.TBEmpresaEMP_EMAIL.Value);
              FormProdutosFast.frxReport4.Variables['HEADER3']:=QuotedStr(DM.TBEmpresaEMP_CNPJ.Value);
              FormProdutosFast.frxReport4.Variables['DATAINICIAL']:=QuotedStr(MaskEdit1.Text);
              FormProdutosFast.frxReport4.Variables['DATAFINAL']:=QuotedStr(MaskEdit2.Text);
              FormProdutosFast.frxReport4.Variables['STATUS']:=QuotedStr(ComboBox1.Text);
              FormProdutosFast.frxReport4.Variables['TIPO']:=QuotedStr(ComboBox4.Text);
              FormProdutosFast.frxReport4.Variables['FAM_CODIGO']:=QuotedStr(Edit13.Text);
              FormProdutosFast.frxReport4.Variables['FAM_DESCRICAO']:=QuotedStr(Edit14.Text);
              FormProdutosFast.frxReport4.Variables['GRU_CODIGO']:=QuotedStr(Edit3.Text);
              FormProdutosFast.frxReport4.Variables['GRU_DESCRICAO']:=QuotedStr(Edit4.Text);
              FormProdutosFast.frxReport4.Variables['MAR_CODIGO']:=QuotedStr(Edit7.Text);
              FormProdutosFast.frxReport4.Variables['MAR_DESCRICAO']:=QuotedStr(Edit8.Text);
              FormProdutosFast.frxReport4.Variables['FOR_CODIGO']:=QuotedStr(Edit11.Text);
              FormProdutosFast.frxReport4.Variables['FOR_NOME']:=QuotedStr(Edit12.Text);
              FormProdutosFast.frxReport4.Variables['UNI_CODIGO']:=QuotedStr(Edit9.Text);
              FormProdutosFast.frxReport4.Variables['UNI_DESCRICAO']:=QuotedStr(Edit10.Text);
              PDF:=ExportarFast(DM,FormProdutosFast.frxReport4,FormProdutosFast);
              FormProdutosFast.Free;
              FormProdutosFast:=nil;
              {$ENDREGION}
            end;
        13: begin
              {$REGION 'Produtos compostos sintético'}
              if Edit14.Text<>'' then Where:=Where+' and PRO_FAMILIA='+QuotedStr(Edit13.Text);
              if Edit4.Text <>'' then Where:=Where+' and PRO_GRUPO='+QuotedStr(Edit3.Text);
              if ComboBox1.Text='ATIVOS' then Where:=Where+' and PRO_STATUS=''A''' else
              if ComboBox1.Text='INATIVOS' then Where:=Where+' and PRO_STATUS=''I''';
              FormProdutosFast:=CriarFormProdutosFast(DM);
              FormProdutosFast.QY10.Close;
              FormProdutosFast.QY10.SQL.Clear;
              FormProdutosFast.QY10.SQL.Add(
                'select PRO_CODIGO, PRO_DTCADASTRO, PRO_ESTOQUEMIN, PRO_ESTOQUEMAX, PRO_ESTOQUEATUAL, PRO_FAMILIA, '+
                'PRO_GRUPO, PRO_NOME, PRO_PRECOVENDA, PRO_UNIDADE, FAM_DESCRICAO, GRU_DESCRICAO from PRODUTOS '+
                'left join FAMILIAS on PRO_FAMILIA=FAM_CODIGO '+
                'left join GRUPOS on PRO_GRUPO=GRU_CODIGO '+
                'where PRO_COMPOSTO=''S'' and PRO_DTCADASTRO between :datainicial and :datafinal '+Where+' '+
                'order by FAM_DESCRICAO, GRU_DESCRICAO, PRO_NOME');
              FormProdutosFast.QY10.ParamByName('datainicial').AsDate:=StrToDate(MaskEdit1.Text,FS);
              FormProdutosFast.QY10.ParamByName('datafinal').AsDate:=StrToDate(MaskEdit2.Text,FS);
              FormProdutosFast.QY10.Open;
              FormProdutosFast.frxReport10.Variables['TITULO']:=QuotedStr('Produtos compostos sintético.');
              FormProdutosFast.frxReport10.Variables['USUARIO']:=QuotedStr(Apelido);
              FormProdutosFast.frxReport10.Variables['HEADER1']:=QuotedStr(DM.TBEmpresaEMP_NOME.Value);
              FormProdutosFast.frxReport10.Variables['HEADER2']:=QuotedStr(DM.TBEmpresaEMP_FONE1.Value+' - '+DM.TBEmpresaEMP_EMAIL.Value);
              FormProdutosFast.frxReport10.Variables['HEADER3']:=QuotedStr(DM.TBEmpresaEMP_CNPJ.Value);
              FormProdutosFast.frxReport10.Variables['DATAINICIAL']:=QuotedStr(MaskEdit1.Text);
              FormProdutosFast.frxReport10.Variables['DATAFINAL']:=QuotedStr(MaskEdit2.Text);
              FormProdutosFast.frxReport10.Variables['STATUS']:=QuotedStr(ComboBox1.Text);
              FormProdutosFast.frxReport10.Variables['FAM_CODIGO']:=QuotedStr(Edit13.Text);
              FormProdutosFast.frxReport10.Variables['FAM_DESCRICAO']:=QuotedStr(Edit14.Text);
              FormProdutosFast.frxReport10.Variables['GRU_CODIGO']:=QuotedStr(Edit3.Text);
              FormProdutosFast.frxReport10.Variables['GRU_DESCRICAO']:=QuotedStr(Edit4.Text);
              PDF:=ExportarFast(DM,FormProdutosFast.frxReport10,FormProdutosFast);
              FormProdutosFast.Free;
              FormProdutosFast:=nil;
              {$ENDREGION}
            end;
        14: begin
              {$REGION 'Produtos compostos analítico'}
              if Edit2.Text<>'' then Where:=Where+' and PRO_CODIGO='+QuotedStr(Edit1.Text);
              if Edit14.Text<>'' then Where:=Where+' and PRO_FAMILIA='+QuotedStr(Edit13.Text);
              if Edit4.Text <>'' then Where:=Where+' and PRO_GRUPO='+QuotedStr(Edit3.Text);
              if ComboBox1.Text='ATIVOS' then Where:=Where+' and PRO_STATUS=''A''' else
              if ComboBox1.Text='INATIVOS' then Where:=Where+' and PRO_STATUS=''I''';
              FormProdutosFast:=CriarFormProdutosFast(DM);
              FormProdutosFast.QY11.Close;
              FormProdutosFast.QY11.SQL.Clear;
              FormProdutosFast.QY11.SQL.Add(
                'select PRO_CODIGO, PRO_DTCADASTRO, PRO_ESTOQUEMIN, PRO_ESTOQUEMAX, PRO_ESTOQUEATUAL, PRO_FAMILIA, PRO_GRUPO, '+
                'PRO_NOME, PRO_PRECOVENDA, PRO_UNIDADE, FAM_DESCRICAO, GRU_DESCRICAO from PRODUTOS '+
                'left join FAMILIAS on PRO_FAMILIA=FAM_CODIGO '+
                'left join GRUPOS on PRO_GRUPO=GRU_CODIGO '+
                'where PRO_COMPOSTO=''S'' and PRO_DTCADASTRO between :datainicial and :datafinal '+Where+' '+
                'order by PRO_NOME');
              FormProdutosFast.QY11.ParamByName('datainicial').AsDate:=StrToDate(MaskEdit1.Text,FS);
              FormProdutosFast.QY11.ParamByName('datafinal').AsDate:=StrToDate(MaskEdit2.Text,FS);
              FormProdutosFast.QY11.Open;

              FormProdutosFast.GerarTabelaCompostos; //gera a tabela de memoria com as composições.

              FormProdutosFast.frxReport11.Variables['TITULO']:=QuotedStr('Produtos compostos analítico.');
              FormProdutosFast.frxReport11.Variables['USUARIO']:=QuotedStr(Apelido);
              FormProdutosFast.frxReport11.Variables['HEADER1']:=QuotedStr(DM.TBEmpresaEMP_NOME.Value);
              FormProdutosFast.frxReport11.Variables['HEADER2']:=QuotedStr(DM.TBEmpresaEMP_FONE1.Value+' - '+DM.TBEmpresaEMP_EMAIL.Value);
              FormProdutosFast.frxReport11.Variables['HEADER3']:=QuotedStr(DM.TBEmpresaEMP_CNPJ.Value);
              FormProdutosFast.frxReport11.Variables['DATAINICIAL']:=QuotedStr(MaskEdit1.Text);
              FormProdutosFast.frxReport11.Variables['DATAFINAL']:=QuotedStr(MaskEdit2.Text);
              FormProdutosFast.frxReport11.Variables['STATUS']:=QuotedStr(ComboBox1.Text);
              FormProdutosFast.frxReport11.Variables['FAM_CODIGO']:=QuotedStr(Edit13.Text);
              FormProdutosFast.frxReport11.Variables['FAM_DESCRICAO']:=QuotedStr(Edit14.Text);
              FormProdutosFast.frxReport11.Variables['GRU_CODIGO']:=QuotedStr(Edit3.Text);
              FormProdutosFast.frxReport11.Variables['GRU_DESCRICAO']:=QuotedStr(Edit4.Text);
              PDF:=ExportarFast(DM,FormProdutosFast.frxReport11,FormProdutosFast);
              FormProdutosFast.Free;
              FormProdutosFast:=nil;
              {$ENDREGION}
            end;
        15: begin
              {$REGION 'Produtos compostos com preço de custo menor que o preço de custo da composição.'}
              if Edit14.Text<>'' then Where:=Where+' and PRO_FAMILIA='+QuotedStr(Edit13.Text);
              if Edit4.Text <>'' then Where:=Where+' and PRO_GRUPO='+QuotedStr(Edit3.Text);
              if Edit8.Text <>'' then Where:=Where+' and PRO_MARCA='+QuotedStr(Edit7.Text);
              if Edit12.Text<>'' then Where:=Where+' and PRO_FORNECEDOR='+QuotedStr(Edit11.Text);
              if Edit10.Text<>'' then Where:=Where+' and PRO_UNIDADE='+QuotedStr(Edit9.Text);
              if ComboBox1.Text='ATIVOS' then Where:=Where+' and PRO_STATUS=''A''' else
              if ComboBox1.Text='INATIVOS' then Where:=Where+' and PRO_STATUS=''I''';
              if ComboBox4.Text='PRODUTO' then Where:=Where+' and PRO_TIPO=''P''' else
              if ComboBox4.Text='SERVIÇO' then Where:=Where+' and PRO_TIPO=''S''';
              FormProdutosFast:=CriarFormProdutosFast(DM);
              FormProdutosFast.QY07.Close;
              FormProdutosFast.QY07.SQL.Clear;
              FormProdutosFast.QY07.SQL.Add(
                'select PRO_CODIGO, PRO_GRUPO, PRO_NOME, PRO_PRECOCUSTO, PRO_PRECOCUSTOCOMP, PRO_PRECOVENDA, GRU_DESCRICAO from PRODUTOS '+
                'left join GRUPOS on PRO_GRUPO=GRU_CODIGO '+
                'where PRO_DTCADASTRO between :datainicial and :datafinal and PRO_COMPOSTO=''S'' and (PRO_PRECOCUSTO < PRO_PRECOCUSTOCOMP) '+Where+' '+
                'order by GRU_DESCRICAO, PRO_NOME');
              FormProdutosFast.QY07.ParamByName('datainicial').AsDate:=StrToDate(MaskEdit1.Text,FS);
              FormProdutosFast.QY07.ParamByName('datafinal').AsDate:=StrToDate(MaskEdit2.Text,FS);
              FormProdutosFast.QY07.Open;
              FormProdutosFast.frxReport7.Variables['TITULO']:=QuotedStr('Produtos compostos com preço de custo menor que o preço de custo da composição.');
              FormProdutosFast.frxReport7.Variables['USUARIO']:=QuotedStr(Apelido);
              FormProdutosFast.frxReport7.Variables['HEADER1']:=QuotedStr(DM.TBEmpresaEMP_NOME.Value);
              FormProdutosFast.frxReport7.Variables['HEADER2']:=QuotedStr(DM.TBEmpresaEMP_FONE1.Value+' - '+DM.TBEmpresaEMP_EMAIL.Value);
              FormProdutosFast.frxReport7.Variables['HEADER3']:=QuotedStr(DM.TBEmpresaEMP_CNPJ.Value);
              FormProdutosFast.frxReport7.Variables['DATAINICIAL']:=QuotedStr(MaskEdit1.Text);
              FormProdutosFast.frxReport7.Variables['DATAFINAL']:=QuotedStr(MaskEdit2.Text);
              FormProdutosFast.frxReport7.Variables['STATUS']:=QuotedStr(ComboBox1.Text);
              FormProdutosFast.frxReport7.Variables['TIPO']:=QuotedStr(ComboBox4.Text);
              FormProdutosFast.frxReport7.Variables['FAM_CODIGO']:=QuotedStr(Edit13.Text);
              FormProdutosFast.frxReport7.Variables['FAM_DESCRICAO']:=QuotedStr(Edit14.Text);
              FormProdutosFast.frxReport7.Variables['GRU_CODIGO']:=QuotedStr(Edit3.Text);
              FormProdutosFast.frxReport7.Variables['GRU_DESCRICAO']:=QuotedStr(Edit4.Text);
              FormProdutosFast.frxReport7.Variables['MAR_CODIGO']:=QuotedStr(Edit7.Text);
              FormProdutosFast.frxReport7.Variables['MAR_DESCRICAO']:=QuotedStr(Edit8.Text);
              FormProdutosFast.frxReport7.Variables['FOR_CODIGO']:=QuotedStr(Edit11.Text);
              FormProdutosFast.frxReport7.Variables['FOR_NOME']:=QuotedStr(Edit12.Text);
              FormProdutosFast.frxReport7.Variables['UNI_CODIGO']:=QuotedStr(Edit9.Text);
              FormProdutosFast.frxReport7.Variables['UNI_DESCRICAO']:=QuotedStr(Edit10.Text);
              PDF:=ExportarFast(DM,FormProdutosFast.frxReport7,FormProdutosFast);
              FormProdutosFast.Free;
              FormProdutosFast:=nil;
             {$ENDREGION}
            end;
        16: begin
              {$REGION 'Produtos compostos de um produto.'}
              if Trim(Edit2.Text)='' then raise Exception.Create('Informe o produto.');

              FormProdutosFast:=CriarFormProdutosFast(DM);
              FormProdutosFast.QY12.Close;
              FormProdutosFast.QY12.ParamByName('codigo').AsInteger:=StrToInt(Edit1.Text);
              FormProdutosFast.QY12.Open;
              FormProdutosFast.frxReport12.Variables['TITULO']:=QuotedStr('Produtos compostos de um produto.');
              FormProdutosFast.frxReport12.Variables['USUARIO']:=QuotedStr(Apelido);
              FormProdutosFast.frxReport12.Variables['HEADER1']:=QuotedStr(DM.TBEmpresaEMP_NOME.Value);
              FormProdutosFast.frxReport12.Variables['HEADER2']:=QuotedStr(DM.TBEmpresaEMP_FONE1.Value+' - '+DM.TBEmpresaEMP_EMAIL.Value);
              FormProdutosFast.frxReport12.Variables['HEADER3']:=QuotedStr(DM.TBEmpresaEMP_CNPJ.Value);
              FormProdutosFast.frxReport12.Variables['DATAINICIAL']:=QuotedStr(MaskEdit1.Text);
              FormProdutosFast.frxReport12.Variables['DATAFINAL']:=QuotedStr(MaskEdit2.Text);
              FormProdutosFast.frxReport12.Variables['STATUS']:=QuotedStr(ComboBox1.Text);
              FormProdutosFast.frxReport12.Variables['FAM_CODIGO']:=QuotedStr(Edit13.Text);
              FormProdutosFast.frxReport12.Variables['FAM_DESCRICAO']:=QuotedStr(Edit14.Text);
              FormProdutosFast.frxReport12.Variables['GRU_CODIGO']:=QuotedStr(Edit3.Text);
              FormProdutosFast.frxReport12.Variables['GRU_DESCRICAO']:=QuotedStr(Edit4.Text);
              PDF:=ExportarFast(DM,FormProdutosFast.frxReport12,FormProdutosFast);
              FormProdutosFast.Free;
              FormProdutosFast:=nil;
              {$ENDREGION}
            end;
        17: begin
              {$REGION 'Produtos por grupo sem foto.'}
              if Edit14.Text<>'' then Where:=Where+' and PRO_FAMILIA='+QuotedStr(Edit13.Text);
              if Edit4.Text <>'' then Where:=Where+' and PRO_GRUPO='+QuotedStr(Edit3.Text);
              if Edit8.Text <>'' then Where:=Where+' and PRO_MARCA='+QuotedStr(Edit7.Text);
              if Edit12.Text<>'' then Where:=Where+' and PRO_FORNECEDOR='+QuotedStr(Edit11.Text);
              if Edit10.Text<>'' then Where:=Where+' and PRO_UNIDADE='+QuotedStr(Edit9.Text);
              if ComboBox1.Text='ATIVOS' then Where:=Where+' and PRO_STATUS=''A''' else
              if ComboBox1.Text='INATIVOS' then Where:=Where+' and PRO_STATUS=''I''';
              if ComboBox4.Text='PRODUTO' then Where:=Where+' and PRO_TIPO=''P''' else
              if ComboBox4.Text='SERVIÇO' then Where:=Where+' and PRO_TIPO=''S''';
              FormProdutosFast:=CriarFormProdutosFast(DM);
              FormProdutosFast.QY17.Close;
              FormProdutosFast.QY17.SQL.Clear;
              FormProdutosFast.QY17.SQL.Add(
                'select PRO_CODIGO, PRO_CODIGOFAB, PRO_CODIGOBARRAS, PRO_ESTOQUEATUAL, PRO_GRUPO, '+
                'PRO_NOME, PRO_TIPO, GRU_DESCRICAO from PRODUTOS '+
                'left join GRUPOS on PRO_GRUPO=GRU_CODIGO '+
                'left join PRODUTOSFOTOS on PRO_CODIGO=PRF_PRODUTO '+
                'where PRF_PRODUTO is null and PRO_DTCADASTRO between :datainicial and :datafinal '+Where+' '+
                'order by GRU_DESCRICAO, PRO_NOME');
              FormProdutosFast.QY17.ParamByName('datainicial').AsDate:=StrToDate(MaskEdit1.Text,FS);
              FormProdutosFast.QY17.ParamByName('datafinal').AsDate:=StrToDate(MaskEdit2.Text,FS);
              FormProdutosFast.QY17.Open;
              FormProdutosFast.frxReport17.Variables['TITULO']:=QuotedStr('Produtos por grupo sem foto.');
              FormProdutosFast.frxReport17.Variables['USUARIO']:=QuotedStr(Apelido);
              FormProdutosFast.frxReport17.Variables['HEADER1']:=QuotedStr(DM.TBEmpresaEMP_NOME.Value);
              FormProdutosFast.frxReport17.Variables['HEADER2']:=QuotedStr(DM.TBEmpresaEMP_FONE1.Value+' - '+DM.TBEmpresaEMP_EMAIL.Value);
              FormProdutosFast.frxReport17.Variables['HEADER3']:=QuotedStr(DM.TBEmpresaEMP_CNPJ.Value);
              FormProdutosFast.frxReport17.Variables['DATAINICIAL']:=QuotedStr(MaskEdit1.Text);
              FormProdutosFast.frxReport17.Variables['DATAFINAL']:=QuotedStr(MaskEdit2.Text);
              FormProdutosFast.frxReport17.Variables['STATUS']:=QuotedStr(ComboBox1.Text);
              FormProdutosFast.frxReport17.Variables['TIPO']:=QuotedStr(ComboBox4.Text);
              FormProdutosFast.frxReport17.Variables['FAM_CODIGO']:=QuotedStr(Edit13.Text);
              FormProdutosFast.frxReport17.Variables['FAM_DESCRICAO']:=QuotedStr(Edit14.Text);
              FormProdutosFast.frxReport17.Variables['GRU_CODIGO']:=QuotedStr(Edit3.Text);
              FormProdutosFast.frxReport17.Variables['GRU_DESCRICAO']:=QuotedStr(Edit4.Text);
              FormProdutosFast.frxReport17.Variables['MAR_CODIGO']:=QuotedStr(Edit7.Text);
              FormProdutosFast.frxReport17.Variables['MAR_DESCRICAO']:=QuotedStr(Edit8.Text);
              FormProdutosFast.frxReport17.Variables['FOR_CODIGO']:=QuotedStr(Edit11.Text);
              FormProdutosFast.frxReport17.Variables['FOR_NOME']:=QuotedStr(Edit12.Text);
              FormProdutosFast.frxReport17.Variables['UNI_CODIGO']:=QuotedStr(Edit9.Text);
              FormProdutosFast.frxReport17.Variables['UNI_DESCRICAO']:=QuotedStr(Edit10.Text);
              PDF:=ExportarFast(DM,FormProdutosFast.frxReport17,FormProdutosFast);
              FormProdutosFast.Free;
              FormProdutosFast:=nil;
              {$ENDREGION}
            end;
        18: begin
              {$REGION 'Produtos por unidade de medida.'}
              if Edit14.Text<>'' then Where:=Where+' and PRO_FAMILIA='+QuotedStr(Edit13.Text);
              if Edit4.Text <>'' then Where:=Where+' and PRO_GRUPO='+QuotedStr(Edit3.Text);
              if Edit8.Text <>'' then Where:=Where+' and PRO_MARCA='+QuotedStr(Edit7.Text);
              if Edit12.Text<>'' then Where:=Where+' and PRO_FORNECEDOR='+QuotedStr(Edit11.Text);
              if Edit10.Text<>'' then Where:=Where+' and PRO_UNIDADE='+QuotedStr(Edit9.Text);
              if ComboBox1.Text='ATIVOS' then Where:=Where+' and PRO_STATUS=''A''' else
              if ComboBox1.Text='INATIVOS' then Where:=Where+' and PRO_STATUS=''I''';
              if ComboBox4.Text='PRODUTO' then Where:=Where+' and PRO_TIPO=''P''' else
              if ComboBox4.Text='SERVIÇO' then Where:=Where+' and PRO_TIPO=''S''';
              FormProdutosFast:=CriarFormProdutosFast(DM);
              FormProdutosFast.QY02.Close;
              FormProdutosFast.QY02.SQL.Clear;
              FormProdutosFast.QY02.SQL.Add(
                'select PRO_CODIGO, PRO_CODIGOFAB, PRO_CODIGOBARRAS, PRO_GRUPO, PRO_NOME, PRO_UNIDADE, PRO_TIPO, '+
                'PRO_ESTOQUEATUAL, PRO_PRECOVENDA, UNI_DESCRICAO, GRU_DESCRICAO from PRODUTOS '+
                'left join UNIDADES on PRO_UNIDADE=UNI_CODIGO '+
                'left join GRUPOS on PRO_GRUPO=GRU_CODIGO '+
                'where PRO_DTCADASTRO between :datainicial and :datafinal '+Where+' '+
                'order by UNI_DESCRICAO, PRO_NOME');
              FormProdutosFast.QY02.ParamByName('datainicial').AsDate:=StrToDate(MaskEdit1.Text,FS);
              FormProdutosFast.QY02.ParamByName('datafinal').AsDate:=StrToDate(MaskEdit2.Text,FS);
              FormProdutosFast.QY02.Open;
              FormProdutosFast.frxReport2.Variables['TITULO']:=QuotedStr('Produtos por unidade de medida.');
              FormProdutosFast.frxReport2.Variables['USUARIO']:=QuotedStr(Apelido);
              FormProdutosFast.frxReport2.Variables['HEADER1']:=QuotedStr(DM.TBEmpresaEMP_NOME.Value);
              FormProdutosFast.frxReport2.Variables['HEADER2']:=QuotedStr(DM.TBEmpresaEMP_FONE1.Value+' - '+DM.TBEmpresaEMP_EMAIL.Value);
              FormProdutosFast.frxReport2.Variables['HEADER3']:=QuotedStr(DM.TBEmpresaEMP_CNPJ.Value);
              FormProdutosFast.frxReport2.Variables['DATAINICIAL']:=QuotedStr(MaskEdit1.Text);
              FormProdutosFast.frxReport2.Variables['DATAFINAL']:=QuotedStr(MaskEdit2.Text);
              FormProdutosFast.frxReport2.Variables['STATUS']:=QuotedStr(ComboBox1.Text);
              FormProdutosFast.frxReport2.Variables['TIPO']:=QuotedStr(ComboBox4.Text);
              FormProdutosFast.frxReport2.Variables['FAM_CODIGO']:=QuotedStr(Edit13.Text);
              FormProdutosFast.frxReport2.Variables['FAM_DESCRICAO']:=QuotedStr(Edit14.Text);
              FormProdutosFast.frxReport2.Variables['GRU_CODIGO']:=QuotedStr(Edit3.Text);
              FormProdutosFast.frxReport2.Variables['GRU_DESCRICAO']:=QuotedStr(Edit4.Text);
              FormProdutosFast.frxReport2.Variables['MAR_CODIGO']:=QuotedStr(Edit7.Text);
              FormProdutosFast.frxReport2.Variables['MAR_DESCRICAO']:=QuotedStr(Edit8.Text);
              FormProdutosFast.frxReport2.Variables['FOR_CODIGO']:=QuotedStr(Edit11.Text);
              FormProdutosFast.frxReport2.Variables['FOR_NOME']:=QuotedStr(Edit12.Text);
              FormProdutosFast.frxReport2.Variables['UNI_CODIGO']:=QuotedStr(Edit9.Text);
              FormProdutosFast.frxReport2.Variables['UNI_DESCRICAO']:=QuotedStr(Edit10.Text);
              PDF:=ExportarFast(DM,FormProdutosFast.frxReport2,FormProdutosFast);
              FormProdutosFast.Free;
              FormProdutosFast:=nil;
              {$ENDREGION}
            end;
        19: begin
              {$REGION 'Produtos vs Produtos Reais.'}
              if Edit14.Text<>'' then Where:=Where+' and A.PRO_FAMILIA='+QuotedStr(Edit13.Text);
              if Edit4.Text <>'' then Where:=Where+' and A.PRO_GRUPO='+QuotedStr(Edit3.Text);
              if Edit8.Text <>'' then Where:=Where+' and A.PRO_MARCA='+QuotedStr(Edit7.Text);
              if Edit12.Text<>'' then Where:=Where+' and A.PRO_FORNECEDOR='+QuotedStr(Edit11.Text);
              if Edit10.Text<>'' then Where:=Where+' and A.PRO_UNIDADE='+QuotedStr(Edit9.Text);
              if ComboBox1.Text='ATIVOS' then Where:=Where+' and PRO_STATUS=''A''' else
              if ComboBox1.Text='INATIVOS' then Where:=Where+' and PRO_STATUS=''I''';
              if ComboBox4.Text='PRODUTO' then Where:=Where+' and PRO_TIPO=''P''' else
              if ComboBox4.Text='SERVIÇO' then Where:=Where+' and PRO_TIPO=''S''';
              FormProdutosFast:=CriarFormProdutosFast(DM);
              FormProdutosFast.QY05.Close;
              FormProdutosFast.QY05.SQL.Clear;
              FormProdutosFast.QY05.SQL.Add(
                'select A.PRO_CODIGO, A.PRO_CONVERSAO, A.PRO_NOME, A.PRO_PRODUTOREAL, B.PRO_NOME as PRO_NOMEREAL from PRODUTOS A '+
                'left join PRODUTOS B on A.PRO_PRODUTOREAL=B.PRO_CODIGO '+
                'where A.PRO_DTCADASTRO between :datainicial and :datafinal and A.PRO_PRODUTOREAL<>0 '+Where+' '+
                'order by A.PRO_NOME');
              FormProdutosFast.QY05.ParamByName('datainicial').AsDate:=StrToDate(MaskEdit1.Text,FS);
              FormProdutosFast.QY05.ParamByName('datafinal').AsDate:=StrToDate(MaskEdit2.Text,FS);
              FormProdutosFast.QY05.Open;
              FormProdutosFast.frxReport5.Variables['TITULO']:=QuotedStr('Produtos vs produtos reais.');
              FormProdutosFast.frxReport5.Variables['USUARIO']:=QuotedStr(Apelido);
              FormProdutosFast.frxReport5.Variables['HEADER1']:=QuotedStr(DM.TBEmpresaEMP_NOME.Value);
              FormProdutosFast.frxReport5.Variables['HEADER2']:=QuotedStr(DM.TBEmpresaEMP_FONE1.Value+' - '+DM.TBEmpresaEMP_EMAIL.Value);
              FormProdutosFast.frxReport5.Variables['HEADER3']:=QuotedStr(DM.TBEmpresaEMP_CNPJ.Value);
              FormProdutosFast.frxReport5.Variables['DATAINICIAL']:=QuotedStr(MaskEdit1.Text);
              FormProdutosFast.frxReport5.Variables['DATAFINAL']:=QuotedStr(MaskEdit2.Text);
              FormProdutosFast.frxReport5.Variables['STATUS']:=QuotedStr(ComboBox1.Text);
              FormProdutosFast.frxReport5.Variables['TIPO']:=QuotedStr(ComboBox4.Text);
              FormProdutosFast.frxReport5.Variables['FAM_CODIGO']:=QuotedStr(Edit13.Text);
              FormProdutosFast.frxReport5.Variables['FAM_DESCRICAO']:=QuotedStr(Edit14.Text);
              FormProdutosFast.frxReport5.Variables['GRU_CODIGO']:=QuotedStr(Edit3.Text);
              FormProdutosFast.frxReport5.Variables['GRU_DESCRICAO']:=QuotedStr(Edit4.Text);
              FormProdutosFast.frxReport5.Variables['MAR_CODIGO']:=QuotedStr(Edit7.Text);
              FormProdutosFast.frxReport5.Variables['MAR_DESCRICAO']:=QuotedStr(Edit8.Text);
              FormProdutosFast.frxReport5.Variables['FOR_CODIGO']:=QuotedStr(Edit11.Text);
              FormProdutosFast.frxReport5.Variables['FOR_NOME']:=QuotedStr(Edit12.Text);
              FormProdutosFast.frxReport5.Variables['UNI_CODIGO']:=QuotedStr(Edit9.Text);
              FormProdutosFast.frxReport5.Variables['UNI_DESCRICAO']:=QuotedStr(Edit10.Text);
              PDF:=ExportarFast(DM,FormProdutosFast.frxReport5,FormProdutosFast);
              FormProdutosFast.Free;
              FormProdutosFast:=nil;
              {$ENDREGION}
            end;
        20: begin
              {$REGION 'Posição atual do estoque.'}
              if ComboBox5.Text='N' then Where:=' and PRO_ESTOQUEATUAL<>0';
              if Edit15.Text<>'' then Where:=Where+' and PRO_LOCALIZACAO='+QuotedStr(Edit15.Text);
              if Edit14.Text<>'' then Where:=Where+' and PRO_FAMILIA='+QuotedStr(Edit13.Text);
              if Edit4.Text <>'' then Where:=Where+' and PRO_GRUPO='+QuotedStr(Edit3.Text);
              if Edit8.Text <>'' then Where:=Where+' and PRO_MARCA='+QuotedStr(Edit7.Text);
              if Edit12.Text<>'' then Where:=Where+' and PRO_FORNECEDOR='+QuotedStr(Edit11.Text);
              if Edit10.Text<>'' then Where:=Where+' and PRO_UNIDADE='+QuotedStr(Edit9.Text);
              if ComboBox1.Text='ATIVOS' then Where:=Where+' and PRO_STATUS=''A''' else
              if ComboBox1.Text='INATIVOS' then Where:=Where+' and PRO_STATUS=''I''';
              if ComboBox4.Text='PRODUTO' then Where:=Where+' and PRO_TIPO=''P''' else
              if ComboBox4.Text='SERVIÇO' then Where:=Where+' and PRO_TIPO=''S''';
              FormProdutosFast:=CriarFormProdutosFast(DM);
              FormProdutosFast.QY08.Close;
              FormProdutosFast.QY08.SQL.Clear;
              FormProdutosFast.QY08.SQL.Add(
                'select PRO_CODIGO, PRO_ESTOQUEATUAL, PRO_ESTOQUEMAX, PRO_ESTOQUEMIN, PRO_FAMILIA, PRO_GRUPO, '+
                'PRO_NOME, PRO_PRECOCUSTO, PRO_UNIDADE, GRU_DESCRICAO, FAM_DESCRICAO from PRODUTOS '+
                'left join FAMILIAS on PRO_FAMILIA=FAM_CODIGO '+
                'left join GRUPOS on PRO_GRUPO=GRU_CODIGO '+
                'where PRO_DTCADASTRO between :datainicial and :datafinal '+Where+' '+
                'order by FAM_DESCRICAO, GRU_DESCRICAO, PRO_NOME');
              FormProdutosFast.QY08.ParamByName('datainicial').AsDate:=StrToDate(MaskEdit1.Text,FS);
              FormProdutosFast.QY08.ParamByName('datafinal').AsDate:=StrToDate(MaskEdit2.Text,FS);
              FormProdutosFast.QY08.Open;
              FormProdutosFast.frxReport8.Variables['TITULO']:=QuotedStr('Posição atual do estoque');
              FormProdutosFast.frxReport8.Variables['USUARIO']:=QuotedStr(Apelido);
              FormProdutosFast.frxReport8.Variables['HEADER1']:=QuotedStr(DM.TBEmpresaEMP_NOME.Value);
              FormProdutosFast.frxReport8.Variables['HEADER2']:=QuotedStr(DM.TBEmpresaEMP_FONE1.Value+' - '+DM.TBEmpresaEMP_EMAIL.Value);
              FormProdutosFast.frxReport8.Variables['HEADER3']:=QuotedStr(DM.TBEmpresaEMP_CNPJ.Value);
              FormProdutosFast.frxReport8.Variables['DATAINICIAL']:=QuotedStr(MaskEdit1.Text);
              FormProdutosFast.frxReport8.Variables['DATAFINAL']:=QuotedStr(MaskEdit2.Text);
              FormProdutosFast.frxReport8.Variables['STATUS']:=QuotedStr(ComboBox1.Text);
              FormProdutosFast.frxReport8.Variables['TIPO']:=QuotedStr(ComboBox4.Text);
              FormProdutosFast.frxReport8.Variables['FAM_CODIGO']:=QuotedStr(Edit13.Text);
              FormProdutosFast.frxReport8.Variables['FAM_DESCRICAO']:=QuotedStr(Edit14.Text);
              FormProdutosFast.frxReport8.Variables['GRU_CODIGO']:=QuotedStr(Edit3.Text);
              FormProdutosFast.frxReport8.Variables['GRU_DESCRICAO']:=QuotedStr(Edit4.Text);
              FormProdutosFast.frxReport8.Variables['MAR_CODIGO']:=QuotedStr(Edit7.Text);
              FormProdutosFast.frxReport8.Variables['MAR_DESCRICAO']:=QuotedStr(Edit8.Text);
              FormProdutosFast.frxReport8.Variables['FOR_CODIGO']:=QuotedStr(Edit11.Text);
              FormProdutosFast.frxReport8.Variables['FOR_NOME']:=QuotedStr(Edit12.Text);
              FormProdutosFast.frxReport8.Variables['UNI_CODIGO']:=QuotedStr(Edit9.Text);
              FormProdutosFast.frxReport8.Variables['UNI_DESCRICAO']:=QuotedStr(Edit10.Text);
              FormProdutosFast.frxReport8.Variables['QTDEZERO']:=QuotedStr(ComboBox5.Text);
              FormProdutosFast.frxReport8.Variables['SEMVALORES']:=QuotedStr('N');
              PDF:=ExportarFast(DM,FormProdutosFast.frxReport8,FormProdutosFast);
              FormProdutosFast.Free;
              FormProdutosFast:=nil;
              {$ENDREGION}
            end;
        21: begin
              {$REGION 'Posição atual do estoque - sem valores.'}
              if ComboBox5.Text='N' then Where:=' and PRO_ESTOQUEATUAL<>0';
              if Edit15.Text<>'' then Where:=Where+' and PRO_LOCALIZACAO='+QuotedStr(Edit15.Text);
              if Edit14.Text<>'' then Where:=Where+' and PRO_FAMILIA='+QuotedStr(Edit13.Text);
              if Edit4.Text <>'' then Where:=Where+' and PRO_GRUPO='+QuotedStr(Edit3.Text);
              if Edit8.Text <>'' then Where:=Where+' and PRO_MARCA='+QuotedStr(Edit7.Text);
              if Edit12.Text<>'' then Where:=Where+' and PRO_FORNECEDOR='+QuotedStr(Edit11.Text);
              if Edit10.Text<>'' then Where:=Where+' and PRO_UNIDADE='+QuotedStr(Edit9.Text);
              if ComboBox1.Text='ATIVOS' then Where:=Where+' and PRO_STATUS=''A''' else
              if ComboBox1.Text='INATIVOS' then Where:=Where+' and PRO_STATUS=''I''';
              if ComboBox4.Text='PRODUTO' then Where:=Where+' and PRO_TIPO=''P''' else
              if ComboBox4.Text='SERVIÇO' then Where:=Where+' and PRO_TIPO=''S''';
              FormProdutosFast:=CriarFormProdutosFast(DM);
              FormProdutosFast.QY08.Close;
              FormProdutosFast.QY08.SQL.Clear;
              FormProdutosFast.QY08.SQL.Add(
                'select PRO_CODIGO, PRO_ESTOQUEATUAL, PRO_ESTOQUEMAX, PRO_ESTOQUEMIN, PRO_FAMILIA, PRO_GRUPO, '+
                'PRO_NOME, PRO_PRECOCUSTO, PRO_UNIDADE, GRU_DESCRICAO, FAM_DESCRICAO from PRODUTOS '+
                'left join FAMILIAS on PRO_FAMILIA=FAM_CODIGO '+
                'left join GRUPOS on PRO_GRUPO=GRU_CODIGO '+
                'where PRO_DTCADASTRO between :datainicial and :datafinal '+Where+' '+
                'order by FAM_DESCRICAO, GRU_DESCRICAO, PRO_NOME');
              FormProdutosFast.QY08.ParamByName('datainicial').AsDate:=StrToDate(MaskEdit1.Text,FS);
              FormProdutosFast.QY08.ParamByName('datafinal').AsDate:=StrToDate(MaskEdit2.Text,FS);
              FormProdutosFast.QY08.Open;
              FormProdutosFast.frxReport8.Variables['TITULO']:=QuotedStr('Posição atual do estoque - sem valores');
              FormProdutosFast.frxReport8.Variables['USUARIO']:=QuotedStr(Apelido);
              FormProdutosFast.frxReport8.Variables['HEADER1']:=QuotedStr(DM.TBEmpresaEMP_NOME.Value);
              FormProdutosFast.frxReport8.Variables['HEADER2']:=QuotedStr(DM.TBEmpresaEMP_FONE1.Value+' - '+DM.TBEmpresaEMP_EMAIL.Value);
              FormProdutosFast.frxReport8.Variables['HEADER3']:=QuotedStr(DM.TBEmpresaEMP_CNPJ.Value);
              FormProdutosFast.frxReport8.Variables['DATAINICIAL']:=QuotedStr(MaskEdit1.Text);
              FormProdutosFast.frxReport8.Variables['DATAFINAL']:=QuotedStr(MaskEdit2.Text);
              FormProdutosFast.frxReport8.Variables['STATUS']:=QuotedStr(ComboBox1.Text);
              FormProdutosFast.frxReport8.Variables['TIPO']:=QuotedStr(ComboBox4.Text);
              FormProdutosFast.frxReport8.Variables['FAM_CODIGO']:=QuotedStr(Edit13.Text);
              FormProdutosFast.frxReport8.Variables['FAM_DESCRICAO']:=QuotedStr(Edit14.Text);
              FormProdutosFast.frxReport8.Variables['GRU_CODIGO']:=QuotedStr(Edit3.Text);
              FormProdutosFast.frxReport8.Variables['GRU_DESCRICAO']:=QuotedStr(Edit4.Text);
              FormProdutosFast.frxReport8.Variables['MAR_CODIGO']:=QuotedStr(Edit7.Text);
              FormProdutosFast.frxReport8.Variables['MAR_DESCRICAO']:=QuotedStr(Edit8.Text);
              FormProdutosFast.frxReport8.Variables['FOR_CODIGO']:=QuotedStr(Edit11.Text);
              FormProdutosFast.frxReport8.Variables['FOR_NOME']:=QuotedStr(Edit12.Text);
              FormProdutosFast.frxReport8.Variables['UNI_CODIGO']:=QuotedStr(Edit9.Text);
              FormProdutosFast.frxReport8.Variables['UNI_DESCRICAO']:=QuotedStr(Edit10.Text);
              FormProdutosFast.frxReport8.Variables['QTDEZERO']:=QuotedStr(ComboBox5.Text);
              FormProdutosFast.frxReport8.Variables['SEMVALORES']:=QuotedStr('S');
              PDF:=ExportarFast(DM,FormProdutosFast.frxReport8,FormProdutosFast);
              FormProdutosFast.Free;
              FormProdutosFast:=nil;
              {$ENDREGION}
            end;
        22: begin
              {$REGION 'Posição atual do estoque por almoxarifado.'}
              if Trim(Edit5.Text)='' then raise Exception.Create('Informe o almoxarifado.');

              if ComboBox5.Text='N' then Where:=' and PRO_ESTOQUEATUAL<>0';
              if Edit15.Text<>'' then Where:=Where+' and PRO_LOCALIZACAO='+QuotedStr(Edit15.Text);
              if Edit14.Text<>'' then Where:=Where+' and PRO_FAMILIA='+QuotedStr(Edit13.Text);
              if Edit4.Text <>'' then Where:=Where+' and PRO_GRUPO='+QuotedStr(Edit3.Text);
              if Edit8.Text <>'' then Where:=Where+' and PRO_MARCA='+QuotedStr(Edit7.Text);
              if Edit12.Text<>'' then Where:=Where+' and PRO_FORNECEDOR='+QuotedStr(Edit11.Text);
              if Edit10.Text<>'' then Where:=Where+' and PRO_UNIDADE='+QuotedStr(Edit9.Text);
              if ComboBox1.Text='ATIVOS' then Where:=Where+' and PRO_STATUS=''A''' else
              if ComboBox1.Text='INATIVOS' then Where:=Where+' and PRO_STATUS=''I''';
              if ComboBox4.Text='PRODUTO' then Where:=Where+' and PRO_TIPO=''P''' else
              if ComboBox4.Text='SERVIÇO' then Where:=Where+' and PRO_TIPO=''S''';
              FormProdutosFast:=CriarFormProdutosFast(DM);
              FormProdutosFast.QY09.Close;
              FormProdutosFast.QY09.SQL.Clear;
              FormProdutosFast.QY09.SQL.Add(
                'select PRO_CODIGO, PRO_NOME, PRO_GRUPO, PRO_FAMILIA, PRO_PRECOCUSTO, PRO_ESTOQUEATUAL, PRO_ESTOQUEMAX, '+
                'PRO_ESTOQUEMIN, PRO_UNIDADE, GRU_DESCRICAO, FAM_DESCRICAO, PRQ_QUANTIDADE from PRODUTOSQTDE '+
                'left join PRODUTOS on PRQ_PRODUTO=PRO_CODIGO '+
                'left join FAMILIAS on PRO_FAMILIA=FAM_CODIGO '+
                'left join GRUPOS on PRO_GRUPO=GRU_CODIGO '+
                'where PRO_DTCADASTRO between :datainicial and :datafinal and PRQ_ALMOXARIFADO=:almoxarifado '+Where+' '+
                'order by FAM_DESCRICAO, GRU_DESCRICAO, PRO_NOME');
              FormProdutosFast.QY09.ParamByName('datainicial').AsDate:=StrToDate(MaskEdit1.Text,FS);
              FormProdutosFast.QY09.ParamByName('datafinal').AsDate:=StrToDate(MaskEdit2.Text,FS);
              FormProdutosFast.QY09.ParamByName('almoxarifado').AsInteger:=StrToInt(Edit5.Text);
              FormProdutosFast.QY09.Open;
              FormProdutosFast.frxReport9.Variables['TITULO']:=QuotedStr('Posição atual do estoque por almoxarifado');
              FormProdutosFast.frxReport9.Variables['USUARIO']:=QuotedStr(Apelido);
              FormProdutosFast.frxReport9.Variables['HEADER1']:=QuotedStr(DM.TBEmpresaEMP_NOME.Value);
              FormProdutosFast.frxReport9.Variables['HEADER2']:=QuotedStr(DM.TBEmpresaEMP_FONE1.Value+' - '+DM.TBEmpresaEMP_EMAIL.Value);
              FormProdutosFast.frxReport9.Variables['HEADER3']:=QuotedStr(DM.TBEmpresaEMP_CNPJ.Value);
              FormProdutosFast.frxReport9.Variables['DATAINICIAL']:=QuotedStr(MaskEdit1.Text);
              FormProdutosFast.frxReport9.Variables['DATAFINAL']:=QuotedStr(MaskEdit2.Text);
              FormProdutosFast.frxReport9.Variables['STATUS']:=QuotedStr(ComboBox1.Text);
              FormProdutosFast.frxReport9.Variables['TIPO']:=QuotedStr(ComboBox4.Text);
              FormProdutosFast.frxReport9.Variables['ALM_CODIGO']:=QuotedStr(Edit5.Text);
              FormProdutosFast.frxReport9.Variables['ALM_DESCRICAO']:=QuotedStr(Edit6.Text);
              FormProdutosFast.frxReport9.Variables['FAM_CODIGO']:=QuotedStr(Edit13.Text);
              FormProdutosFast.frxReport9.Variables['FAM_DESCRICAO']:=QuotedStr(Edit14.Text);
              FormProdutosFast.frxReport9.Variables['GRU_CODIGO']:=QuotedStr(Edit3.Text);
              FormProdutosFast.frxReport9.Variables['GRU_DESCRICAO']:=QuotedStr(Edit4.Text);
              FormProdutosFast.frxReport9.Variables['MAR_CODIGO']:=QuotedStr(Edit7.Text);
              FormProdutosFast.frxReport9.Variables['MAR_DESCRICAO']:=QuotedStr(Edit8.Text);
              FormProdutosFast.frxReport9.Variables['FOR_CODIGO']:=QuotedStr(Edit11.Text);
              FormProdutosFast.frxReport9.Variables['FOR_NOME']:=QuotedStr(Edit12.Text);
              FormProdutosFast.frxReport9.Variables['UNI_CODIGO']:=QuotedStr(Edit9.Text);
              FormProdutosFast.frxReport9.Variables['UNI_DESCRICAO']:=QuotedStr(Edit10.Text);
              FormProdutosFast.frxReport9.Variables['QTDEZERO']:=QuotedStr(ComboBox5.Text);
              FormProdutosFast.frxReport9.Variables['SEMVALORES']:=QuotedStr('N');
              PDF:=ExportarFast(DM,FormProdutosFast.frxReport9,FormProdutosFast);
              FormProdutosFast.Free;
              FormProdutosFast:=nil;
              {$ENDREGION}
            end;
        23: begin
              {$REGION 'Posição atual do estoque por almoxarifado - sem valores.'}
              if Trim(Edit5.Text)='' then raise Exception.Create('Informe o almoxarifado.');

              if ComboBox5.Text='N' then Where:=' and PRO_ESTOQUEATUAL<>0';
              if Edit15.Text<>'' then Where:=Where+' and PRO_LOCALIZACAO='+QuotedStr(Edit15.Text);
              if Edit14.Text<>'' then Where:=Where+' and PRO_FAMILIA='+QuotedStr(Edit13.Text);
              if Edit4.Text <>'' then Where:=Where+' and PRO_GRUPO='+QuotedStr(Edit3.Text);
              if Edit8.Text <>'' then Where:=Where+' and PRO_MARCA='+QuotedStr(Edit7.Text);
              if Edit12.Text<>'' then Where:=Where+' and PRO_FORNECEDOR='+QuotedStr(Edit11.Text);
              if Edit10.Text<>'' then Where:=Where+' and PRO_UNIDADE='+QuotedStr(Edit9.Text);
              if ComboBox1.Text='ATIVOS' then Where:=Where+' and PRO_STATUS=''A''' else
              if ComboBox1.Text='INATIVOS' then Where:=Where+' and PRO_STATUS=''I''';
              if ComboBox4.Text='PRODUTO' then Where:=Where+' and PRO_TIPO=''P''' else
              if ComboBox4.Text='SERVIÇO' then Where:=Where+' and PRO_TIPO=''S''';
              FormProdutosFast:=CriarFormProdutosFast(DM);
              FormProdutosFast.QY09.Close;
              FormProdutosFast.QY09.SQL.Clear;
              FormProdutosFast.QY09.SQL.Add(
                'select PRO_CODIGO, PRO_NOME, PRO_GRUPO, PRO_FAMILIA, PRO_PRECOCUSTO, PRO_ESTOQUEATUAL, PRO_ESTOQUEMAX, '+
                'PRO_ESTOQUEMIN, PRO_UNIDADE, GRU_DESCRICAO, FAM_DESCRICAO, PRQ_QUANTIDADE from PRODUTOSQTDE '+
                'left join PRODUTOS on PRQ_PRODUTO=PRO_CODIGO '+
                'left join FAMILIAS on PRO_FAMILIA=FAM_CODIGO '+
                'left join GRUPOS on PRO_GRUPO=GRU_CODIGO '+
                'where PRO_DTCADASTRO between :datainicial and :datafinal and PRQ_ALMOXARIFADO=:almoxarifado '+Where+' '+
                'order by FAM_DESCRICAO, GRU_DESCRICAO, PRO_NOME');
              FormProdutosFast.QY09.ParamByName('datainicial').AsDate:=StrToDate(MaskEdit1.Text,FS);
              FormProdutosFast.QY09.ParamByName('datafinal').AsDate:=StrToDate(MaskEdit2.Text,FS);
              FormProdutosFast.QY09.ParamByName('almoxarifado').AsInteger:=StrToInt(Edit5.Text);
              FormProdutosFast.QY09.Open;
              FormProdutosFast.frxReport9.Variables['TITULO']:=QuotedStr('Posição atual do estoque por almoxarifado - sem valores');
              FormProdutosFast.frxReport9.Variables['USUARIO']:=QuotedStr(Apelido);
              FormProdutosFast.frxReport9.Variables['HEADER1']:=QuotedStr(DM.TBEmpresaEMP_NOME.Value);
              FormProdutosFast.frxReport9.Variables['HEADER2']:=QuotedStr(DM.TBEmpresaEMP_FONE1.Value+' - '+DM.TBEmpresaEMP_EMAIL.Value);
              FormProdutosFast.frxReport9.Variables['HEADER3']:=QuotedStr(DM.TBEmpresaEMP_CNPJ.Value);
              FormProdutosFast.frxReport9.Variables['DATAINICIAL']:=QuotedStr(MaskEdit1.Text);
              FormProdutosFast.frxReport9.Variables['DATAFINAL']:=QuotedStr(MaskEdit2.Text);
              FormProdutosFast.frxReport9.Variables['STATUS']:=QuotedStr(ComboBox1.Text);
              FormProdutosFast.frxReport9.Variables['TIPO']:=QuotedStr(ComboBox4.Text);
              FormProdutosFast.frxReport9.Variables['ALM_CODIGO']:=QuotedStr(Edit5.Text);
              FormProdutosFast.frxReport9.Variables['ALM_DESCRICAO']:=QuotedStr(Edit6.Text);
              FormProdutosFast.frxReport9.Variables['FAM_CODIGO']:=QuotedStr(Edit13.Text);
              FormProdutosFast.frxReport9.Variables['FAM_DESCRICAO']:=QuotedStr(Edit14.Text);
              FormProdutosFast.frxReport9.Variables['GRU_CODIGO']:=QuotedStr(Edit3.Text);
              FormProdutosFast.frxReport9.Variables['GRU_DESCRICAO']:=QuotedStr(Edit4.Text);
              FormProdutosFast.frxReport9.Variables['MAR_CODIGO']:=QuotedStr(Edit7.Text);
              FormProdutosFast.frxReport9.Variables['MAR_DESCRICAO']:=QuotedStr(Edit8.Text);
              FormProdutosFast.frxReport9.Variables['FOR_CODIGO']:=QuotedStr(Edit11.Text);
              FormProdutosFast.frxReport9.Variables['FOR_NOME']:=QuotedStr(Edit12.Text);
              FormProdutosFast.frxReport9.Variables['UNI_CODIGO']:=QuotedStr(Edit9.Text);
              FormProdutosFast.frxReport9.Variables['UNI_DESCRICAO']:=QuotedStr(Edit10.Text);
              FormProdutosFast.frxReport9.Variables['QTDEZERO']:=QuotedStr(ComboBox5.Text);
              FormProdutosFast.frxReport9.Variables['SEMVALORES']:=QuotedStr('S');
              PDF:=ExportarFast(DM,FormProdutosFast.frxReport9,FormProdutosFast);
              FormProdutosFast.Free;
              FormProdutosFast:=nil;
              {$ENDREGION}
            end;
      end;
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
    FreeAndNil(FormProdutosFast);
  end;
end;

end.
