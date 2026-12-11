//Atualizacoes:
//2026.12.08 - Criada: exportar a tabela de produtos em CSV ou XLS (FormProdutosExportar do Firenet), op exportar de firenet/produtos.
unit ProdutosExportar;

//##############################################################################
// FormProdutosExportar do Firenet (BitBtn1Click = CSV, PngBitBtn1Click = XLS).//
// Campos do form:                                                            //
//   DATABASE    MaskEdit1 (aaaa-mm-dd): o estoque e o EST_ESTOQUEPOSTERIOR   //
//               da ultima movimentacao ate a data e so produtos cadastrados  //
//               ate ela.                                                     //
//   CAMPOS      CheckListBox1: chaves separadas por virgula (lista Colunas). //
//               As colunas saem sempre na ordem do Firenet.                  //
//   TIPOS       CheckListBox2: os 2 digitos do tipo do item (00..10, 99);    //
//               vazio = todos.                                               //
//   SEMESTOQUE  CheckBox16 (S/N): tira os produtos com estoque <= 0.         //
//   FORMATO     CSV (separado por ";") ou XLS (tabela HTML, como o Firenet). //
// Devolve o arquivo em base64 (ARQUIVO, NOME, TIPO, REGISTROS).              //
// Diferencas de proposito:                                                   //
//  - o XLS do Firenet filtrava o tipo do item pela lista de campos           //
//    (CheckListBox1); aqui os dois formatos usam os tipos;                   //
//  - o XLS tinha o cabecalho "CLASSIFICACAO FISCAL;EXCECAO" numa coluna so;  //
//  - o estoque na data vem na mesma consulta (subselect), e nao uma consulta //
//    por produto;                                                            //
//  - numeros com virgula decimal (pt-BR), texto do CSV entre aspas quando    //
//    tem ";" ou aspas, HTML escapado e arquivos em UTF-8.                    //
// Mantido do Firenet: sem movimentacao ate a data, o estoque e o atual so se //
// a coluna Estoque Atual foi marcada (senao 0, inclusive nos totais e no     //
// filtro de estoque zerado).                                                 //
//##############################################################################

interface

uses System.SysUtils, System.JSON, Horse, DataModFirenet;

function Exportar(DM: TDMFirenet; Req: THorseRequest): TJSONObject;

implementation
uses System.Classes, System.NetEncoding, Data.DB, Main, Funcoes;

const
  PrefixLog='PRODUTOS.EXPORTAR: ';

type
  TColuna=record
    Chave, Titulo, Campo: String; //Campo vazio = calculado (estoque e totais).
  end;

const
  //a ordem e a do CheckListBox1 do Firenet.
  Colunas: array[0..34] of TColuna=(
    (Chave:'BENEFICIO';        Titulo:'BENEFICIO';           Campo:'PRO_BENEFICIO'),
    (Chave:'CEST';             Titulo:'CEST';                Campo:'PRO_CEST'),
    (Chave:'CLASSFISCAL';      Titulo:'CLASSIFICACAO FISCAL';Campo:'PRO_CLASSFISCAL'), //+ EXCECAO
    (Chave:'CODIGO';           Titulo:'CODIGO';              Campo:'PRO_CODIGO'),
    (Chave:'CODIGOBARRAS';     Titulo:'CODIGO BARRAS';       Campo:'PRO_CODIGOBARRAS'),
    (Chave:'COMPOEBASEICMS';   Titulo:'COMPOE BASE ICMS';    Campo:'PRO_COMPOEBASEICMS'),
    (Chave:'COMPOEBASEICMSST'; Titulo:'COMPOE BASE ICMS ST'; Campo:'PRO_COMPOEBASEICMSST'),
    (Chave:'COMPOSTO';         Titulo:'COMPOSTO';            Campo:'PRO_COMPOSTO'),
    (Chave:'CSTCOFINS';        Titulo:'CST COFINS';          Campo:'PRO_CSTCOFINS'),
    (Chave:'CSTICMS';          Titulo:'CST ICMS';            Campo:'PRO_CSTICMS'),
    (Chave:'CSTIPI';           Titulo:'CST IPI';             Campo:'PRO_CSTIPI'),
    (Chave:'CSTPIS';           Titulo:'CST PIS';             Campo:'PRO_CSTPIS'),
    (Chave:'ENQUADRAMENTOIPI'; Titulo:'ENQUADRAMENTO IPI';   Campo:'PRO_ENQUADRAMENTOIPI'),
    (Chave:'ESTOQUEATUAL';     Titulo:'ESTOQUE ATUAL';       Campo:''),
    (Chave:'ESTOQUEMIN';       Titulo:'ESTOQUE MINIMO';      Campo:'PRO_ESTOQUEMIN'),
    (Chave:'ESTOQUEMAX';       Titulo:'ESTOQUE MAXIMO';      Campo:'PRO_ESTOQUEMAX'),
    (Chave:'FAMILIA';          Titulo:'FAMILIA';             Campo:'FAM_DESCRICAO'),
    (Chave:'FCI';              Titulo:'FCI';                 Campo:'PRO_FCI'),
    (Chave:'GRUPO';            Titulo:'GRUPO';               Campo:'GRU_DESCRICAO'),
    (Chave:'INCENTIVOISS';     Titulo:'INCENTIVO FISCAL';    Campo:'PRO_INCENTIVOISS'),
    (Chave:'INDICADORISS';     Titulo:'INDICADOR ISS';       Campo:'PRO_INDICADORISS'),
    (Chave:'MARGEM';           Titulo:'MARGEM (%)';          Campo:'PRO_MARGEM'),
    (Chave:'MODICMS';          Titulo:'MODALIDADE ICMS';     Campo:'PRO_MODICMS'),
    (Chave:'MODICMSST';        Titulo:'MODALIDADE ICMS ST';  Campo:'PRO_MODICMSST'),
    (Chave:'NOME';             Titulo:'NOME';                Campo:'PRO_NOME'),
    (Chave:'ORIGEM';           Titulo:'ORIGEM';              Campo:'PRO_ORIGEM'),
    (Chave:'PRECOCUSTO';       Titulo:'PRECO DE CUSTO';      Campo:'PRO_PRECOCUSTO'),
    (Chave:'PRECOVENDA';       Titulo:'PRECO DE VENDA';      Campo:'PRO_PRECOVENDA'),
    (Chave:'STATUS';           Titulo:'STATUS';              Campo:'PRO_STATUS'),
    (Chave:'TIPO';             Titulo:'TIPO (P OU S)';       Campo:'PRO_TIPO'),
    (Chave:'TIPOITEM';         Titulo:'TIPO PRODUTO';        Campo:'PRO_TIPOITEM'),
    (Chave:'TIPOISS';          Titulo:'TIPO SERVICO';        Campo:'PRO_TIPOISS'),
    (Chave:'TOTALCUSTO';       Titulo:'TOTAL CUSTO';         Campo:''),
    (Chave:'TOTALVENDA';       Titulo:'TOTAL VENDA';         Campo:''),
    (Chave:'UNIDADE';          Titulo:'UNIDADE';             Campo:'PRO_UNIDADE')
  );

  //CheckListBox2 do Firenet: os valores gravados em PRO_TIPOITEM.
  TiposItem: array[0..11] of String=(
    '00 - MERCADORIA PARA REVENDA',
    '01 - MATERIA-PRIMA',
    '02 - EMBALAGEM',
    '03 - PRODUTO EM PROCESSO',
    '04 - PRODUTO ACABADO',
    '05 - SUBPRODUTO',
    '06 - PRODUTO INTERMEDIARIO',
    '07 - MATERIAL DE USO E CONSUMO',
    '08 - ATIVO IMOBILIZADO',
    '09 - SERVICOS',
    '10 - OUTROS INSUMOS',
    '99 - OUTROS'
  );

var
  FSBR: TFormatSettings;

function Lista(const Texto: String): TArray<String>;
//"A, B,C" -> ['A','B','C'] em maiusculas, sem vazios.
var S: String;
begin
  Result:=[];
  for S in Texto.Split([',',';']) do
  if Trim(S)<>'' then Result:=Result+[UpperCase(Trim(S))];
end;

function Contem(const L: TArray<String>; const Valor: String): Boolean;
var S: String;
begin
  Result:=False;
  for S in L do
  if S=Valor then Exit(True);
end;

function Numero(V: Double): String;
begin
  Result:=FormatFloat('0.########',V,FSBR);
end;

function ValorCampo(F: TField): String;
begin
  if F.IsNull then Exit('');
  if F.DataType in [ftFloat, ftCurrency, ftBCD, ftFMTBcd, ftExtended, ftSingle] then
  Result:=Numero(F.AsExtended) else
  Result:=Trim(F.AsString);
end;

function TextoCSV(const S: String): String;
begin
  if (Pos(';',S)>0) or (Pos('"',S)>0) or (Pos(#10,S)>0) or (Pos(#13,S)>0) then
  Result:='"'+StringReplace(S,'"','""',[rfReplaceAll])+'"' else
  Result:=S;
end;

function TextoHTML(const S: String): String;
begin
  Result:=StringReplace(S,'&','&amp;',[rfReplaceAll]);
  Result:=StringReplace(Result,'<','&lt;',[rfReplaceAll]);
  Result:=StringReplace(Result,'>','&gt;',[rfReplaceAll]);
end;

function Exportar(DM: TDMFirenet; Req: THorseRequest): TJSONObject;
var
  Campos, Tipos, Valores: TArray<String>;
  Marcadas: array[0..34] of Boolean;
  DataBase: TDateTime;
  Formato, Where, S: String;
  SemEstoque, CSV, Algum: Boolean;
  I, Registros: Integer;
  Estoque: String;
  EstoqueE: Double;
  Saida: TStringBuilder;
  Bytes: TBytes;
  B64: TBase64Encoding;
  Dados: TJSONObject;

  procedure Linha(const Celulas: TArray<String>);
  var J: Integer;
  begin
    if CSV then
    begin
      for J:=0 to High(Celulas) do
      begin
        if J>0 then Saida.Append(';');
        Saida.Append(TextoCSV(Celulas[J]));
      end;
      Saida.Append(#13#10);
    end else
    begin
      Saida.Append('<tr>');
      for J:=0 to High(Celulas) do
      Saida.Append('<td>').Append(TextoHTML(Celulas[J])).Append('</td>');
      Saida.Append('</tr>'#13#10);
    end;
  end;

begin
  Saida:=nil;
  B64:=nil;
  try
    try
      {$REGION 'Filtros'}
      S:=Trim(Req.ContentFields.Field('DATABASE').AsString);
      if not TryEncodeDate(StrToIntDef(Copy(S,1,4),0),StrToIntDef(Copy(S,6,2),0),StrToIntDef(Copy(S,9,2),0),DataBase) then
      raise Exception.Create('Informe a Data Base.');
      Formato:=UpperCase(Trim(Req.ContentFields.Field('FORMATO').AsString));
      if Formato='' then Formato:='CSV';
      if (Formato<>'CSV') and (Formato<>'XLS') then
      raise Exception.Create('Formato inválido: '+Formato+'.');
      CSV:=Formato='CSV';
      SemEstoque:=UpperCase(Req.ContentFields.Field('SEMESTOQUE').AsString)='S';

      Campos:=Lista(Req.ContentFields.Field('CAMPOS').AsString);
      Algum:=False;
      for I:=0 to High(Colunas) do
      begin
        Marcadas[I]:=Contem(Campos,Colunas[I].Chave);
        Algum:=Algum or Marcadas[I];
      end;
      if not Algum then
      raise Exception.Create('Selecione os campos que deseja exportar.');

      //tipos do item: so os da lista fixa entram no SQL.
      Tipos:=Lista(Req.ContentFields.Field('TIPOS').AsString);
      Where:='';
      for I:=0 to High(TiposItem) do
      if Contem(Tipos,Copy(TiposItem[I],1,2)) then
      Where:=Where+', '+QuotedStr(TiposItem[I]);
      if Where<>'' then
      Where:=' and PRO_TIPOITEM in ('+Copy(Where,3,MaxInt)+') ';
      {$ENDREGION}
      FormMain.Logar(PrefixLog+'(exportar) '+Formato+' data base '+DateToStr(DataBase)+', campos: '+String.Join(',',Campos));

      DM.Query1.Close;
      DM.Query1.SQL.Text:=
        'select PRODUTOS.*, FAM_DESCRICAO, GRU_DESCRICAO, '+
        '(select first 1 EST_ESTOQUEPOSTERIOR from ESTOQUE where EST_PRODUTO=PRO_CODIGO and EST_DATA<=:data order by EST_CODIGO desc) as ESTOQUEDATA '+
        'from PRODUTOS '+
        'left join FAMILIAS on PRO_FAMILIA=FAM_CODIGO '+
        'left join GRUPOS on PRO_GRUPO=GRU_CODIGO '+
        'where PRO_DTCADASTRO<=:database '+Where+'order by PRO_CODIGO';
      DM.Query1.ParamByName('data').AsDate:=DataBase;
      DM.Query1.ParamByName('database').AsDate:=DataBase;
      DM.Query1.Open;

      Saida:=TStringBuilder.Create;
      if not CSV then
      Saida.Append('<html><head><meta charset="utf-8"></head><body><table>'#13#10);

      //cabecalho
      Valores:=[];
      for I:=0 to High(Colunas) do
      if Marcadas[I] then
      begin
        Valores:=Valores+[Colunas[I].Titulo];
        if Colunas[I].Chave='CLASSFISCAL' then Valores:=Valores+['EXCECAO'];
      end;
      Linha(Valores);

      Registros:=0;
      while not DM.Query1.Eof do
      begin
        //estoque como no Firenet: o atual (so com a coluna marcada) ou o da ultima movimentacao ate a data base.
        Estoque:='';
        EstoqueE:=0;
        if Marcadas[13] then
        begin
          Estoque:=ValorCampo(DM.Query1.FieldByName('PRO_ESTOQUEATUAL'));
          EstoqueE:=DM.Query1.FieldByName('PRO_ESTOQUEATUAL').AsExtended;
        end;
        if not DM.Query1.FieldByName('ESTOQUEDATA').IsNull then
        begin
          Estoque:=ValorCampo(DM.Query1.FieldByName('ESTOQUEDATA'));
          EstoqueE:=DM.Query1.FieldByName('ESTOQUEDATA').AsExtended;
        end;
        if SemEstoque and (EstoqueE<=0) then
        begin
          DM.Query1.Next;
          Continue;
        end;

        Valores:=[];
        for I:=0 to High(Colunas) do
        if Marcadas[I] then
        begin
          if Colunas[I].Chave='ESTOQUEATUAL' then Valores:=Valores+[Estoque] else
          if Colunas[I].Chave='TOTALCUSTO' then Valores:=Valores+[Numero(EstoqueE*DM.Query1.FieldByName('PRO_PRECOCUSTO').AsExtended)] else
          if Colunas[I].Chave='TOTALVENDA' then Valores:=Valores+[Numero(EstoqueE*DM.Query1.FieldByName('PRO_PRECOVENDA').AsExtended)] else
          begin
            Valores:=Valores+[ValorCampo(DM.Query1.FieldByName(Colunas[I].Campo))];
            if Colunas[I].Chave='CLASSFISCAL' then Valores:=Valores+[ValorCampo(DM.Query1.FieldByName('PRO_EXCECAO'))];
          end;
        end;
        Linha(Valores);
        Inc(Registros);
        DM.Query1.Next;
      end;
      DM.Query1.Close;
      if not CSV then
      Saida.Append('</table></body></html>'#13#10);

      //UTF-8 com BOM: o Excel reconhece os acentos.
      Bytes:=TEncoding.UTF8.GetPreamble+TEncoding.UTF8.GetBytes(Saida.ToString);
      B64:=TBase64Encoding.Create(0);
      Dados:=TJSONObject.Create;
      Dados.AddPair('ARQUIVO',B64.EncodeBytesToString(Bytes));
      if CSV then
      begin
        Dados.AddPair('NOME','produtos.csv');
        Dados.AddPair('TIPO','text/csv');
      end else
      begin
        Dados.AddPair('NOME','produtos.xls');
        Dados.AddPair('TIPO','application/vnd.ms-excel');
      end;
      Dados.AddPair('REGISTROS',TJSONNumber.Create(Registros));
      Result:=TJSONObject.Create;
      Result.AddPair('erro','N');
      Result.AddPair('msg',Dados);
    except on ex:Exception do
      begin
        FormMain.Logar(PrefixLog+'(exportar) exception: '+ex.Message);
        Result:=TJSONObject.Create;
        Result.AddPair('erro','S');
        Result.AddPair('token','valido');
        Result.AddPair('msg',ex.Message);
      end;
    end;
  finally
    DM.Query1.Close;
    Saida.Free;
    B64.Free;
  end;
end;

initialization
  FSBR:=TFormatSettings.Create('pt-BR');

end.
