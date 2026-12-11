//Atualizacoes:
//2026.12.07 - Criada: atualizar campos em todos os itens da venda ou da NF-e (FormVendasAlterarProdutos e FormNfeAlterarProdutos do
//             Firenet), com a opcao de gravar tambem no cadastro dos produtos.
unit AtualizarItens;

//##############################################################################
// Campos (CAMPOS = lista separada por virgula, cada um com o valor num campo  //
// de mesmo nome na requisicao): ALIQCBS, ALIQCOFINS, ALIQIBSMUN, ALIQIBSUF,  //
// ALIQICMS, ALIQICMSST, ALIQIPI, ALIQPIS, CEST, CFOP, CLASSFISCAL (com o     //
// EXCECAO), COMPOEBASEICMS, CSTCOFINS, CSTICMS, CSTIPI, CSTPIS e UNIDADE.    //
// PRODUTOS=S grava tambem no PRODUTOS (menos CBS e IBS, que o produto nao    //
// tem), como o CheckBox15 do Firenet.                                        //
// Diferenca do Firenet: os itens sao gravados pela TBVendasItens/TBNfeItens  //
// (Edit + Post), e o BeforePost recalcula o item, no lugar do update por SQL //
// seguido de Edit/Post; depois a rota recalcula os totais da capa. A aliq.   //
// do PIS era gravada como inteiro no item (StrToInt) e dava erro com casas   //
// decimais; aqui vai como numero.                                            //
//##############################################################################

interface

uses System.SysUtils, System.JSON, Horse, DataModFirenet;

type
  TVisualizar=function(DM: TDMFirenet; Req: THorseRequest): TJSONObject; //o Visualizar da rota (devolve o registro com os itens).

function AtualizarItensVenda(DM: TDMFirenet; Req: THorseRequest; Visualizar: TVisualizar): TJSONObject;
function AtualizarItensNfe(DM: TDMFirenet; Req: THorseRequest; Visualizar: TVisualizar): TJSONObject;

implementation
uses System.Classes, System.StrUtils, Data.DB, FireDAC.Comp.Client, Main, Funcoes;

const
  PrefixLog='ATUALIZARITENS: ';

type
  TTipoCampo=(tcNumero, tcInteiro, tcTexto);
  TCampoItem=record
    Chave: String;      //sufixo do campo do item (VEI_/NFI_) e nome na requisicao
    Rotulo: String;
    Tipo: TTipoCampo;
    Produto: String;    //campo no PRODUTOS; vazio = o produto nao tem
  end;
  TValores=array of Variant;

function CamposItem: TArray<TCampoItem>;
//a mesma lista do CheckListBox1 do Firenet.
  function C(const Chave, Rotulo: String; Tipo: TTipoCampo; const Produto: String): TCampoItem;
  begin
    Result.Chave:=Chave;
    Result.Rotulo:=Rotulo;
    Result.Tipo:=Tipo;
    Result.Produto:=Produto;
  end;
begin
  Result:=[C('ALIQCBS'       ,'Aliq. CBS'     ,tcNumero ,''),
           C('ALIQCOFINS'    ,'Aliq. COFINS'  ,tcNumero ,'PRO_ALIQCOFINS'),
           C('ALIQIBSMUN'    ,'Aliq. IBS Mun.',tcNumero ,''),
           C('ALIQIBSUF'     ,'Aliq. IBS UF'  ,tcNumero ,''),
           C('ALIQICMS'      ,'Aliq. ICMS'    ,tcNumero ,'PRO_ALIQICMS'),
           C('ALIQICMSST'    ,'Aliq. ICMS ST' ,tcNumero ,'PRO_ALIQICMSST'),
           C('ALIQIPI'       ,'Aliq. IPI'     ,tcNumero ,'PRO_ALIQIPI'),
           C('ALIQPIS'       ,'Aliq. PIS'     ,tcNumero ,'PRO_ALIQPIS'),
           C('CEST'          ,'CEST'          ,tcTexto  ,'PRO_CEST'),
           C('CFOP'          ,'CFOP'          ,tcInteiro,'PRO_CFOP'),
           C('CLASSFISCAL'   ,'Class. Fiscal' ,tcTexto  ,'PRO_CLASSFISCAL'),
           C('COMPOEBASEICMS','Compõe BC'     ,tcTexto  ,'PRO_COMPOEBASEICMS'),
           C('CSTCOFINS'     ,'CST COFINS'    ,tcInteiro,'PRO_CSTCOFINS'),
           C('CSTICMS'       ,'CST ICMS'      ,tcInteiro,'PRO_CSTICMS'),
           C('CSTIPI'        ,'CST IPI'       ,tcInteiro,'PRO_CSTIPI'),
           C('CSTPIS'        ,'CST PIS'       ,tcInteiro,'PRO_CSTPIS'),
           C('UNIDADE'       ,'Unidade'       ,tcTexto  ,'PRO_UNIDADE')];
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

function LerNumero(const Texto, Rotulo: String): Double;
//aceita virgula ou ponto como separador decimal.
var
  S: String;
  FS: TFormatSettings;
begin
  S:=StringReplace(Trim(Texto),',','.',[rfReplaceAll]);
  FS:=TFormatSettings.Invariant;
  if not TryStrToFloat(S,Result,FS) then
  raise Exception.Create('Valor inválido em '+Rotulo+': '+Texto);
end;

procedure LerCampos(DM: TDMFirenet; Req: THorseRequest; out Campos: TArray<TCampoItem>; out Valores: TValores; out Excecao: Integer);
//os campos marcados (CAMPOS), com o valor de cada um conferido (checagens do BitBtn1Click do Firenet).
var
  Marcados: TStringList;
  Campo: TCampoItem;
  Texto: String;
  Valor: Integer;
begin
  Campos:=[];
  Valores:=nil;
  Excecao:=0;
  Marcados:=TStringList.Create;
  try
    Marcados.CommaText:=UpperCase(Req.ContentFields.Field('CAMPOS').AsString);
    for Campo in CamposItem do
    begin
      if Marcados.IndexOf(Campo.Chave)<0 then Continue;
      Texto:=Trim(Req.ContentFields.Field(Campo.Chave).AsString);
      if Texto='' then
      raise Exception.Create('Você selecionou campos mas não informou um valor para eles. Confira o campo '+Campo.Rotulo+'.');
      Campos:=Campos+[Campo];
      SetLength(Valores,Length(Valores)+1);
      case Campo.Tipo of
        tcNumero : Valores[High(Valores)]:=LerNumero(Texto,Campo.Rotulo);
        tcInteiro: begin
                     if not TryStrToInt(Texto,Valor) then
                     raise Exception.Create('Valor inválido em '+Campo.Rotulo+': '+Texto);
                     Valores[High(Valores)]:=Valor;
                   end;
        tcTexto  : Valores[High(Valores)]:=UpperCase(San(Texto));
      end;
    end;
  finally
    Marcados.Free;
  end;
  if Length(Campos)=0 then
  raise Exception.Create('Você deve selecionar os campos que quer atualizar.');

  for Valor:=0 to High(Campos) do
  begin
    if Campos[Valor].Chave='COMPOEBASEICMS' then
      if (Valores[Valor]<>'S') and (Valores[Valor]<>'N') then
      raise Exception.Create('Compõe BC deve ser S ou N.');
    if Campos[Valor].Chave='CFOP' then
    begin
      DM.Query1.Close;
      DM.Query1.SQL.Text:='select count(*) from NATUREZAS where NAT_CODIGO=:codigo';
      DM.Query1.ParamByName('codigo').AsInteger:=Valores[Valor];
      DM.Query1.Open;
      if DM.Query1.Fields[0].AsInteger=0 then
      raise Exception.Create('CFOP não encontrada.');
      DM.Query1.Close;
    end;
    if Campos[Valor].Chave='CLASSFISCAL' then
    Excecao:=SoNumeros(Req.ContentFields.Field('EXCECAO').AsString);
  end;
end;

procedure GravarItens(DM: TDMFirenet; Req: THorseRequest; Itens: TFDQuery; const Prefixo: String;
  const Campos: TArray<TCampoItem>; const Valores: TValores; Excecao: Integer; out Quantidade: Integer);
//grava os campos em todos os itens (o BeforePost recalcula cada um) e, com PRODUTOS=S, no cadastro do produto do item.
var
  i, j: Integer;
  SQLProduto, Apelido: String;
  Produtos: TStringList;
begin
  Quantidade:=0;
  Apelido:=ApelidoUsuario(Req);
  Produtos:=TStringList.Create;
  try
    Produtos.Sorted:=True;
    Produtos.Duplicates:=dupIgnore;
    Itens.Open;
    Itens.First;
    while not Itens.Eof do
    begin
      Itens.Edit;
      for i:=0 to High(Campos) do
      begin
        Itens.FieldByName(Prefixo+Campos[i].Chave).Value:=Valores[i];
        if Campos[i].Chave='CLASSFISCAL' then
        Itens.FieldByName(Prefixo+'EXCECAO').AsInteger:=Excecao;
      end;
      Itens.Post;
      Inc(Quantidade);
      if Itens.FieldByName(Prefixo+'PRODUTO').AsInteger>0 then
      Produtos.Add(Itens.FieldByName(Prefixo+'PRODUTO').AsString);
      Itens.Next;
    end;
    Itens.Close;

    if UpperCase(Trim(Req.ContentFields.Field('PRODUTOS').AsString))<>'S' then Exit;
    SQLProduto:='';
    for i:=0 to High(Campos) do
    begin
      if Campos[i].Produto='' then Continue;
      SQLProduto:=SQLProduto+Campos[i].Produto+'=:'+Campos[i].Produto+', ';
      if Campos[i].Chave='CLASSFISCAL' then SQLProduto:=SQLProduto+'PRO_EXCECAO=:PRO_EXCECAO, ';
    end;
    if SQLProduto='' then Exit; //so CBS/IBS, que o produto nao tem.
    SQLProduto:='update PRODUTOS set '+SQLProduto+'PRO_USUARIO=:usuario, PRO_DTATUALIZACAO=:data, PRO_HRATUALIZACAO=:hora where PRO_CODIGO=:codigo';
    for i:=0 to Produtos.Count-1 do
    begin
      DM.Query1.Close;
      DM.Query1.SQL.Text:=SQLProduto;
      for j:=0 to High(Campos) do
      begin
        if Campos[j].Produto='' then Continue;
        case Campos[j].Tipo of
          tcNumero : DM.Query1.ParamByName(Campos[j].Produto).AsFloat:=Valores[j];
          tcInteiro: DM.Query1.ParamByName(Campos[j].Produto).AsInteger:=Valores[j];
          tcTexto  : DM.Query1.ParamByName(Campos[j].Produto).AsString:=Valores[j];
        end;
        if Campos[j].Chave='CLASSFISCAL' then DM.Query1.ParamByName('PRO_EXCECAO').AsInteger:=Excecao;
      end;
      DM.Query1.ParamByName('usuario').AsString:=Apelido;
      DM.Query1.ParamByName('data').AsDate:=Date;
      DM.Query1.ParamByName('hora').AsTime:=Time;
      DM.Query1.ParamByName('codigo').AsInteger:=StrToInt(Produtos[i]);
      DM.Query1.ExecSQL;
    end;
  finally
    Produtos.Free;
  end;
end;

function AtualizarItensVenda(DM: TDMFirenet; Req: THorseRequest; Visualizar: TVisualizar): TJSONObject;
//devolve o Visualizar da rota (venda com os itens).
//op atualizaritens de firenet/vendas: VED_CODIGO, CAMPOS, os valores e PRODUTOS. BitBtn3Click do FormVendas + FormVendasAlterarProdutos.
var
  VED_CODIGO, Excecao, Quantidade: Integer;
  Campos: TArray<TCampoItem>;
  Valores: TValores;
begin
  try
    VED_CODIGO:=SoNumeros(Req.ContentFields.Field('VED_CODIGO').AsString);
    FormMain.Logar(PrefixLog+'(venda) '+VED_CODIGO.ToString+': '+Req.ContentFields.Field('CAMPOS').AsString);
    DM.TBVendas.Close;
    DM.TBVendas.ParamByName('codigo').AsInteger:=VED_CODIGO;
    DM.TBVendas.Open;
    if DM.TBVendas.IsEmpty then
    raise Exception.Create('Nenhuma venda selecionada.');
    if DM.TBVendasVED_STATUS.Value='F' then raise Exception.Create('Este pedido de venda está finalizado.');
    if DM.TBVendasVED_STATUS.Value='C' then raise Exception.Create('Este pedido de venda está cancelado.');
    if DM.TBVendasVED_STATUS.Value='I' then raise Exception.Create('Este pedido de venda está inutilizado.');

    LerCampos(DM,Req,Campos,Valores,Excecao);
    DM.AbrirEmpresaParametros;
    GravarItens(DM,Req,DM.TBVendasItens,'VEI_',Campos,Valores,Excecao,Quantidade);
    DM.CalcularTotaisVenda(True);
    DM.TBVendas.Close;
    FormMain.Logar(PrefixLog+'(venda) '+Quantidade.ToString+' itens alterados');
    Result:=Visualizar(DM,Req); //req contem VED_CODIGO.

  except on ex:Exception do
    begin
      FormMain.Logar(PrefixLog+'(venda) exception: '+ex.Message);
      Result:=RetornoErro(ex.Message);
    end;
  end;
end;

function AtualizarItensNfe(DM: TDMFirenet; Req: THorseRequest; Visualizar: TVisualizar): TJSONObject;
//devolve o Visualizar da rota (NF-e com os itens).
//op atualizaritens de firenet/nfes: NFE_CODIGO, CAMPOS, os valores e PRODUTOS. AtualizarItens1Click do FormNfe + FormNfeAlterarProdutos.
//So NF-e em aberto e sem protocolo (no Firenet, bastava nao estar finalizada, cancelada ou inutilizada).
var
  NFE_CODIGO, Excecao, Quantidade: Integer;
  Campos: TArray<TCampoItem>;
  Valores: TValores;
begin
  try
    NFE_CODIGO:=SoNumeros(Req.ContentFields.Field('NFE_CODIGO').AsString);
    FormMain.Logar(PrefixLog+'(nfe) '+NFE_CODIGO.ToString+': '+Req.ContentFields.Field('CAMPOS').AsString);
    DM.TBNfe.Close;
    DM.TBNfe.ParamByName('codigo').AsInteger:=NFE_CODIGO;
    DM.TBNfe.Open;
    if DM.TBNfe.IsEmpty then
    raise Exception.Create('Nenhuma nota selecionada.');
    if DM.TBNfeNFE_STATUS.Value='F' then raise Exception.Create('Esta nota já está finalizada.');
    if DM.TBNfeNFE_STATUS.Value='C' then raise Exception.Create('Esta nota já está cancelada.');
    if DM.TBNfeNFE_STATUS.Value='I' then raise Exception.Create('Esta nota já está inutilizada.');
    if Trim(DM.TBNfeNFE_PROTOCOLO.Value)<>'' then raise Exception.Create('NF-e autorizada (com protocolo) não pode ser alterada.');

    LerCampos(DM,Req,Campos,Valores,Excecao);
    DM.AbrirEmpresaParametros;
    GravarItens(DM,Req,DM.TBNfeItens,'NFI_',Campos,Valores,Excecao,Quantidade);
    DM.CalcularTotaisNFe(True);
    DM.TBNfe.Close;
    FormMain.Logar(PrefixLog+'(nfe) '+Quantidade.ToString+' itens alterados');
    Result:=Visualizar(DM,Req); //req contem NFE_CODIGO.

  except on ex:Exception do
    begin
      FormMain.Logar(PrefixLog+'(nfe) exception: '+ex.Message);
      Result:=RetornoErro(ex.Message);
    end;
  end;
end;

end.
