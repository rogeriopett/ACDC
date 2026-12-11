//Atualizacoes:
//2026.11.29 - Relatorios do EstoqueRel do Firenet (rel01..rel04, EstoqueFast), em PDF base64.
//2026.11.29 - Controle de acessos: funcoes registradas no RegistrarRotas (RegistrarFuncao); listar e localizar ficam livres.
//2026.11.30 - Libera o objeto do GetUserFromToken no fim das funcoes que o usam (vazava memoria a cada chamada).
unit Firenet.Estoque;

interface

uses Horse, System.JSON, System.SysUtils, DataSet.Serialize, Main, DataModFirenet;

procedure RegistrarRotas;
procedure VerificarOperacao(Req: THorseRequest; Res: THorseResponse; Next: TProc);

function Listar(DM: TDMFirenet; Req: THorseRequest): TJSONObject;
function Visualizar(DM: TDMFirenet; Req: THorseRequest): TJSONObject;
function Inserir(DM: TDMFirenet; Req: THorseRequest): TJSONObject;
function Transferir(DM: TDMFirenet; Req: THorseRequest): TJSONObject;
function Relatorio(DM: TDMFirenet; Req: THorseRequest; Numero: Integer): TJSONObject;

const
  PrefixLog='FIRENET.ESTOQUE: ';
  Campos='EST_CLIENTE, EST_CODIGO, EST_DATA, EST_DESCRICAO, EST_ESTOQUEANTERIOR, EST_ESTOQUEPOSTERIOR, '+
    'EST_NUMDOCTO, EST_PRODUTO, EST_QUANTIDADE, EST_QUANTIDADEREAL, EST_TIPODOCTO, EST_TRANSACAO, PRO_NOME';

implementation
uses Acessos, Funcoes, EstoqueFast, FireDAC.Comp.Client, frxClass, System.StrUtils;

procedure RegistrarRotas;
begin
  THorse.AddCallback(FormMain.Privado()).Post('/firenet/estoque', VerificarOperacao);
  //controle de acessos (Acessos.pas). Livres: listar, localizar e as leituras usadas por outras telas.
  RegistrarFuncao('firenet/estoque','visualizar','Estoque','Visualizar');
  RegistrarFuncao('firenet/estoque','inserir',   'Estoque','Incluir');
  RegistrarFuncao('firenet/estoque','transferir','Estoque','Transferir');
  RegistrarFuncao('firenet/estoque','rel01','Estoque','Relatório por número do documento');
  RegistrarFuncao('firenet/estoque','rel02','Estoque','Relatório por produto');
  RegistrarFuncao('firenet/estoque','rel03','Estoque','Relatório por família');
  RegistrarFuncao('firenet/estoque','rel04','Estoque','Relatório por grupo');
  FormMain.Logar(PrefixLog+'Registrou rotas.');
end;

procedure VerificarOperacao(Req: THorseRequest; Res: THorseResponse; Next: TProc);
var
  DM: TDMFirenet;
  Retorno: TJSONObject;
  Operacao, Empresa: String;
  NumRel: Integer;
begin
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

      //relatorios: so rel01..rel04 exatos (cada um e uma funcao no controle de acessos).
      NumRel:=StrToIntDef(Copy(Operacao,4,2),0);
      if (NumRel<1) or (NumRel>4) or (Operacao<>Format('rel%.2d',[NumRel])) then NumRel:=0;

      if Operacao='listar'     then Res.Send( Listar(DM,Req)     ).Status(200) else
      if Operacao='visualizar' then Res.Send( Visualizar(DM,Req) ).Status(200) else
      if Operacao='inserir'    then Res.Send( Inserir(DM,Req)    ).Status(200) else
      if Operacao='transferir' then Res.Send( Transferir(DM,Req) ).Status(200) else
      if NumRel>0 then Res.Send( Relatorio(DM,Req,NumRel) ).Status(200) else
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

function Listar(DM: TDMFirenet; Req: THorseRequest): TJSONObject;
var
  Pagina, Registros, Skip, EST_CODIGO, EST_PRODUTO: Integer;
  Where, EST_NUMDOCTO, PRO_NOME: String;
  DataInicial, DataFinal: TDate;
  Listagem: TJSONArray;
  Retorno: TJSONObject;
begin
  try
    Pagina     :=SoNumeros(Req.ContentFields.Field('pagina').AsString);
    DataInicial:=Req.ContentFields.Field('datainicial').AsDate;
    DataFinal  :=Req.ContentFields.Field('datafinal').AsDate;

    EST_CODIGO :=Req.ContentFields.Field('EST_CODIGO').AsInteger;
    EST_PRODUTO:=SoNumeros(Req.ContentFields.Field('EST_PRODUTO').AsString);
    PRO_NOME   :=San(Req.ContentFields.Field('PRO_NOME').AsString);

    Where:=' (EST_DATA between :datainicial and :datafinal)';
    if EST_CODIGO<>0    then Where:=Where+' and EST_CODIGO='+EST_CODIGO.ToString;
    if EST_NUMDOCTO<>'' then Where:=Where+' and EST_NUMDOCTO like '+QuotedStr(EST_NUMDOCTO+'%');
    if PRO_NOME<>''     then Where:=Where+' and PRO_NOME like '+QuotedStr(PRO_NOME+'%');

    FormMain.Logar(PrefixLog+'(listar) Pagina: '+Pagina.ToString+', CODIGO: '+EST_CODIGO.ToString+', PRODUTO: '+PRO_NOME+Where);

    Registros:=StrToInt(FormMain.Edit2.Text);
    Skip:=Registros * (Pagina - 1);

    DM.Query1.Close;
    DM.Query1.SQL.Clear;
    DM.Query1.SQL.Add(
      'select first('+Registros.ToString+') skip('+Skip.ToString+') '+Campos+' from ESTOQUE '+
      'left join CLIENTES on EST_CLIENTE=CLI_CODIGO '+
      'left join PRODUTOS on EST_PRODUTO=PRO_CODIGO '+
      'where '+Where+' order by EST_CODIGO desc');
    DM.Query1.ParamByName('datainicial').AsDate:=DataInicial;
    DM.Query1.ParamByName('datafinal').AsDate:=DataFinal;
    DM.Query1.Open;
    DM.Query1.FetchAll;

    Retorno:=TJSONObject.Create;
    Retorno.AddPair('erro','N');
    Retorno.AddPair('rpp',FormMain.Edit2.Text);
    Retorno.AddPair('contador',DM.Query1.RecordCount);
    Retorno.AddPair('msg',DM.Query1.ToJSONArray);

    Result:=Retorno;

  except on ex:exception do
    begin
      Retorno:=TJSONObject.Create;
      Retorno.AddPair('erro','S');
      Retorno.AddPair('token','valido');
      Retorno.AddPair('msg',ex.Message);
      Result:=Retorno;
    end;
  end;
end;

function Visualizar(DM: TDMFirenet; Req: THorseRequest): TJSONObject;
var
  Retorno, Registro: TJSONObject;
  EST_CODIGO: Integer;
begin
  try
    EST_CODIGO:=SoNumeros(Req.ContentFields.Field('EST_CODIGO').AsString);

    FormMain.Logar(PrefixLog+'(visualizar) '+EST_CODIGO.ToString);

    DM.TBEstoque.Close;
    DM.TBEstoque.ParamByName('codigo').AsInteger:=EST_CODIGO;
    DM.TBEstoque.Open;
    if DM.TBEstoque.IsEmpty then
    raise Exception.Create('Registro não encontrado.');

    Registro:=DM.TBEstoque.ToJSONObject;
    Retorno:=TJSONObject.Create;
    Retorno.AddPair('erro','N');
    Retorno.AddPair('msg',Registro);
    DM.TBEstoque.Close;

    Result:=Retorno;

  except on ex:Exception do
    begin
      Retorno:=TJSONObject.Create;
      Retorno.AddPair('erro','S');
      Retorno.AddPair('token','valido');
      Retorno.AddPair('msg',ex.Message);
      Result:=Retorno;
    end;
  end;
end;

function Inserir(DM: TDMFirenet; Req: THorseRequest): TJSONObject;
var
  Retorno, Usuario: TJSONObject;
  EST_ALMOXARIFADO, EST_PRODUTO, EST_VENDEDOR: Integer;
  EST_DESCRICAO, EST_TRANSACAO: String;
  EST_QUANTIDADE, EST_ESTOQUEANTERIOR, EST_ESTOQUEPOSTERIOR: Extended;
  EST_DATA: TDate;
begin
  Usuario:=nil;
  try
    EST_ALMOXARIFADO:=Req.ContentFields.Field('EST_ALMOXARIFADO').AsInteger;
    EST_DATA        :=Req.ContentFields.Field('EST_DATA').AsDate;
    EST_DESCRICAO   :=San(Req.ContentFields.Field('EST_DESCRICAO').AsString);
    EST_PRODUTO     :=Req.ContentFields.Field('EST_PRODUTO').AsInteger;
    EST_QUANTIDADE  :=Req.ContentFields.Field('EST_QUANTIDADE').AsExtended;
    EST_TRANSACAO   :=San(Req.ContentFields.Field('EST_TRANSACAO').AsString);
    EST_VENDEDOR    :=Req.ContentFields.Field('EST_VENDEDOR').AsInteger;

    Obrigatorio(EST_PRODUTO.ToString,'Produto');
    Obrigatorio(EST_ALMOXARIFADO.ToString,'Almoxarifado','0');
    Obrigatorio(DateToStr(EST_DATA),'Data');
    Obrigatorio(EST_DESCRICAO,'Descrição');
    Obrigatorio(EST_QUANTIDADE.ToString,'Quantidade','0');
    Obrigatorio(EST_VENDEDOR.ToString,'Vendedor','0');

    if EST_QUANTIDADE<=0 then
    raise Exception.Create('A quantidade nao pode ser negativa ou igual a zero.');

    Usuario:=GetUserFromToken(Req);

    FormMain.Logar(PrefixLog+'(inserir) ');

    DM.TBProdutos.Close;
    DM.TBProdutos.ParamByName('codigo').AsInteger:=EST_PRODUTO;
    DM.TBProdutos.Open;
    if DM.TBProdutos.IsEmpty then
    raise Exception.Create('Produto não localizado.');

    EST_ESTOQUEANTERIOR:=DM.TBProdutosPRO_ESTOQUEATUAL.AsExtended;

    DM.Query1.Close;
    DM.Query1.SQL.Clear;
    if EST_TRANSACAO='E' then
    begin
      EST_ESTOQUEPOSTERIOR:=EST_ESTOQUEANTERIOR + EST_QUANTIDADE;
      DM.Query1.SQL.Add('update PRODUTOSQTDE set PRQ_QUANTIDADE=(PRQ_QUANTIDADE + :quantidade) where PRQ_PRODUTO=:produto and PRQ_ALMOXARIFADO=:almoxarifado');
    end else
    if EST_TRANSACAO='S' then
    begin
      EST_ESTOQUEPOSTERIOR:=EST_ESTOQUEANTERIOR - EST_QUANTIDADE;
      DM.Query1.SQL.Add('update PRODUTOSQTDE set PRQ_QUANTIDADE=(PRQ_QUANTIDADE - :quantidade) where PRQ_PRODUTO=:produto and PRQ_ALMOXARIFADO=:almoxarifado');
    end else
    raise Exception.Create('Transação de estoque inválida.');

    DM.TBEstoque.Open;
    DM.TBEstoque.Insert;
    DM.TBEstoqueEST_ALMOXARIFADO.Value:=EST_ALMOXARIFADO;
    DM.TBEstoqueEST_CLIENTE.Value:=Req.ContentFields.Field('EST_CLIENTE').AsInteger;
    //DM.TBEstoqueEST_CODIGO.Value:=
    DM.TBEstoqueEST_CONVERSAO.Value:=DM.TBProdutosPRO_CONVERSAO.AsExtended;
    DM.TBEstoqueEST_DATA.Value:=EST_DATA;
    DM.TBEstoqueEST_DESCRICAO.Value:=EST_DESCRICAO;
    DM.TBEstoqueEST_DTATUALIZACAO.Value:=Date;
    DM.TBEstoqueEST_DTCADASTRO.Value:=Date;
    DM.TBEstoqueEST_ESTOQUEANTERIOR.Value:=DM.TBProdutosPRO_ESTOQUEATUAL.Value;
    DM.TBEstoqueEST_ESTOQUEPOSTERIOR.Value:=EST_ESTOQUEPOSTERIOR;
    DM.TBEstoqueEST_FORNECEDOR.Value:=Req.ContentFields.Field('EST_FORNECEDOR').AsInteger;
    DM.TBEstoqueEST_HRATUALIZACAO.Value:=Time;
    DM.TBEstoqueEST_HRCADASTRO.Value:=Time;
    DM.TBEstoqueEST_NUMDOCTO.Value:=San(Req.ContentFields.Field('EST_NUMDOCTO').AsString);
    DM.TBEstoqueEST_OBSERVACOES.Value:=San(Req.ContentFields.Field('EST_OBSERVACOES').AsString,0);
    DM.TBEstoqueEST_PRODUTO.Value:=EST_PRODUTO;
    DM.TBEstoqueEST_PRODUTOREAL.Value:=DM.TBProdutosPRO_PRODUTOREAL.Value;
    DM.TBEstoqueEST_QUANTIDADE.Value:=EST_QUANTIDADE;
    DM.TBEstoqueEST_QUANTIDADEREAL.Value:=EST_QUANTIDADE * DM.TBProdutosPRO_CONVERSAO.Value;
    DM.TBEstoqueEST_TIPODOCTO.Value:=San(Req.ContentFields.Field('EST_TIPODOCTO').AsString);
    DM.TBEstoqueEST_TRANSACAO.Value:=EST_TRANSACAO;
    DM.TBEstoqueEST_USUARIO.Value:=Usuario.GetValue<String>('USU_APELIDO');
    DM.TBEstoqueEST_VALORUNIT.Value:=Req.ContentFields.Field('EST_VALORUNIT').AsExtended;
    DM.TBEstoqueEST_VENDEDOR.Value:=EST_VENDEDOR;
    DM.TBEstoque.Post;

    DM.Query1.ParamByName('produto').AsInteger:=EST_PRODUTO;
    DM.Query1.ParamByName('quantidade').AsFMTBCD:=EST_QUANTIDADE;
    DM.Query1.ParamByName('almoxarifado').AsInteger:=Req.ContentFields.Field('EST_ALMOXARIFADO').AsInteger;
    DM.Query1.ExecSQL;

    DM.Query1.Close;
    DM.Query1.SQL.Clear;
    DM.Query1.SQL.Add('update PRODUTOS set PRO_ESTOQUEATUAL=(select sum(PRQ_QUANTIDADE) from PRODUTOSQTDE where PRQ_PRODUTO=:produto) where PRO_CODIGO=:produto');
    DM.Query1.ParamByName('produto').AsInteger:=EST_PRODUTO;
    DM.Query1.ExecSQL;

    Retorno:=TJSONObject.Create;
    Retorno.AddPair('erro','N');
    Retorno.AddPair('msg',DM.TBEstoque.ToJSONObject);

    DM.TBEstoque.Close;

    Result:=Retorno;
  except on ex:exception do
    begin
      Retorno:=TJSONObject.Create;
      Retorno.AddPair('erro','S');
      Retorno.AddPair('token','valido');
      Retorno.AddPair('msg',ex.Message);
      Result:=Retorno;
    end;
  end;
  FreeAndNil(Usuario); //o GetUserFromToken cria um objeto novo a cada chamada.
end;

function Transferir(DM: TDMFirenet; Req: THorseRequest): TJSONObject;
var
  EST_CODIGO: Integer;
  Retorno: TJSONObject;
begin
  try
    EST_CODIGO:=Req.ContentFields.Field('EST_CODIGO').AsInteger;
    if EST_CODIGO.ToString='0' then
    raise Exception.Create('Código não informado');

    FormMain.Logar(PrefixLog+'(transferir) '+EST_CODIGO.ToString);

    DM.Query1.Close;
    DM.Query1.SQL.Clear;
    DM.Query1.SQL.Add('select EST_CODIGO, EST_DESCRICAO from ESTOQUE where EST_CODIGO=:codigo');
    DM.Query1.ParamByName('codigo').AsInteger:=EST_CODIGO;
    DM.Query1.Open;
    if DM.Query1.IsEmpty then
    raise Exception.Create('Registro não localizado.');

    Retorno:=TJSONObject.Create;
    Retorno.AddPair('erro','N');
    Retorno.AddPair('msg',DM.Query1.ToJSONObject);
    Result:=Retorno;

  except on ex:exception do
    begin
      Retorno:=TJSONObject.Create;
      Retorno.AddPair('erro','S');
      Retorno.AddPair('token','valido');
      Retorno.AddPair('msg',ex.Message);
      Result:=Retorno;
    end;
  end;
end;

//###### RELATORIOS #######
//rel01..rel04: os relatorios do EstoqueRel do Firenet, na mesma ordem e com o mesmo SQL (BitBtn1Click).
function Relatorio(DM: TDMFirenet; Req: THorseRequest; Numero: Integer): TJSONObject;
var Retorno, Usuario: TJSONObject;
  FormEstoqueFast: TFormEstoqueFast;
  QY: TFDQuery;
  Rel: TfrxReport;
  DataInicial, DataFinal: TDate;
  NUMDOCTO, PRO_NOME, FAM_DESCRICAO, GRU_DESCRICAO, Where: String;
  PRO_CODIGO, FAM_CODIGO, GRU_CODIGO, i: Integer;

  procedure V(const Nome, Valor: String);
  begin
    Rel.Variables[Nome]:=QuotedStr(Valor);
  end;

  function Cod(Valor: Integer): String;
  begin
    Result:=IfThen(Valor<>0,Valor.ToString,'');
  end;

begin
  Result:=nil;
  Retorno:=nil;
  Usuario:=nil;
  FormEstoqueFast:=nil;
  try
    {$REGION 'Variaveis'}
    DataInicial  :=Req.ContentFields.Field('datainicial').AsDate;
    DataFinal    :=Req.ContentFields.Field('datafinal').AsDate;
    NUMDOCTO     :=San(Req.ContentFields.Field('NUMDOCTO').AsString);
    PRO_CODIGO   :=Req.ContentFields.Field('PRO_CODIGO').AsInteger;
    PRO_NOME     :=San(Req.ContentFields.Field('PRO_NOME').AsString);
    FAM_CODIGO   :=Req.ContentFields.Field('FAM_CODIGO').AsInteger;
    FAM_DESCRICAO:=San(Req.ContentFields.Field('FAM_DESCRICAO').AsString);
    GRU_CODIGO   :=Req.ContentFields.Field('GRU_CODIGO').AsInteger;
    GRU_DESCRICAO:=San(Req.ContentFields.Field('GRU_DESCRICAO').AsString);

    if (Numero=1) and (Trim(NUMDOCTO)='') then raise Exception.Create('Informe o numero do documento.');
    {$ENDREGION}

    FormMain.Logar(PrefixLog+'(rel'+Format('%.2d',[Numero])+')');

    Usuario:=GetUserFromToken(Req);

    DM.TBEmpresa.Close;
    DM.TBEmpresa.ParamByName('codigo').AsInteger:=1;
    DM.TBEmpresa.Open;

    FormEstoqueFast:=TFormEstoqueFast.Create(nil);
    try
      //conexao da requisicao em todas as queries e transacoes do form (a do .dfm aponta para o DM de projeto, que pode ser de outra empresa).
      for i:=0 to FormEstoqueFast.ComponentCount-1 do
        if FormEstoqueFast.Components[i] is TFDQuery then TFDQuery(FormEstoqueFast.Components[i]).Connection:=DM.FDConnection1 else
        if FormEstoqueFast.Components[i] is TFDTransaction then TFDTransaction(FormEstoqueFast.Components[i]).Connection:=DM.FDConnection1;

      QY :=FormEstoqueFast.FindComponent('QY'+Format('%.2d',[Numero])) as TFDQuery;
      Rel:=FormEstoqueFast.FindComponent('frxReport'+Numero.ToString) as TfrxReport;
      QY.Close;
      QY.SQL.Clear;

      Where:='';
      case Numero of
        01: begin
              {$REGION 'Movimentacao por numero do documento'}
              QY.SQL.Add(
                'select EST_CODIGO, EST_PRODUTO, EST_QUANTIDADE, EST_VALORUNIT, EST_ESTOQUEANTERIOR, EST_ESTOQUEPOSTERIOR, '+
                'EST_DATA, EST_DESCRICAO, EST_NUMDOCTO, EST_TRANSACAO, EST_CLIENTE, PRO_NOME from ESTOQUE '+
                'left join PRODUTOS on EST_PRODUTO=PRO_CODIGO '+
                'where EST_DATA between :datainicial and :datafinal and EST_NUMDOCTO containing :numdocto order by EST_NUMDOCTO, EST_CODIGO');
              QY.ParamByName('numdocto').AsString:=NUMDOCTO;
              {$ENDREGION}
            end;
        02: begin
              {$REGION 'Movimentacao no periodo por produto'}
              if PRO_CODIGO<>0 then Where:=' and EST_PRODUTO='+PRO_CODIGO.ToString;
              QY.SQL.Add(
                'select EST_CODIGO, EST_PRODUTO, EST_QUANTIDADE, EST_VALORUNIT, EST_ESTOQUEANTERIOR, EST_ESTOQUEPOSTERIOR, '+
                'EST_DATA, EST_DESCRICAO, EST_NUMDOCTO, EST_TRANSACAO, EST_CLIENTE, PRO_NOME from ESTOQUE '+
                'left join PRODUTOS on EST_PRODUTO=PRO_CODIGO '+
                'where EST_DATA between :datainicial and :datafinal '+Where+' order by PRO_NOME, EST_DATA, EST_CODIGO');
              {$ENDREGION}
            end;
        03: begin
              {$REGION 'Movimentacao no periodo por familia'}
              if FAM_CODIGO<>0 then Where:=' and PRO_FAMILIA='+FAM_CODIGO.ToString;
              QY.SQL.Add(
                'select EST_CODIGO, EST_PRODUTO, EST_QUANTIDADE, EST_VALORUNIT, EST_ESTOQUEANTERIOR, EST_ESTOQUEPOSTERIOR, '+
                'EST_DATA, EST_DESCRICAO, EST_NUMDOCTO, EST_TRANSACAO, EST_CLIENTE, FAM_DESCRICAO, PRO_FAMILIA, PRO_NOME from ESTOQUE '+
                'left join PRODUTOS on EST_PRODUTO=PRO_CODIGO '+
                'left join FAMILIAS on PRO_FAMILIA=FAM_CODIGO '+
                'where EST_DATA between :datainicial and :datafinal '+Where+' order by FAM_DESCRICAO, PRO_NOME, EST_DATA, EST_CODIGO');
              {$ENDREGION}
            end;
        04: begin
              {$REGION 'Movimentacao no periodo por grupo'}
              if GRU_CODIGO<>0 then Where:=' and PRO_GRUPO='+GRU_CODIGO.ToString;
              QY.SQL.Add(
                'select EST_CODIGO, EST_PRODUTO, EST_QUANTIDADE, EST_VALORUNIT, EST_ESTOQUEANTERIOR, EST_ESTOQUEPOSTERIOR, '+
                'EST_DATA, EST_DESCRICAO, EST_NUMDOCTO, EST_TRANSACAO, EST_CLIENTE, GRU_DESCRICAO, PRO_GRUPO, PRO_NOME from ESTOQUE '+
                'left join PRODUTOS on EST_PRODUTO=PRO_CODIGO '+
                'left join GRUPOS on PRO_GRUPO=GRU_CODIGO '+
                'where EST_DATA between :datainicial and :datafinal '+Where+' order by GRU_DESCRICAO, PRO_NOME, EST_DATA, EST_CODIGO');
              {$ENDREGION}
            end;
      end;
      QY.ParamByName('datainicial').AsDate:=DataInicial;
      QY.ParamByName('datafinal').AsDate:=DataFinal;
      QY.Open;

      V('TITULO','Movimentação estoque.');
      CarregarLogoSVGFast(DM,Rel);
      V('USUARIO',Usuario.GetValue<String>('USU_APELIDO'));
      V('HEADER1',DM.TBEmpresaEMP_NOME.Value);
      V('HEADER2',DM.TBEmpresaEMP_FONE1.Value+' - '+DM.TBEmpresaEMP_EMAIL.Value);
      V('HEADER3',DM.TBEmpresaEMP_CNPJ.Value);
      V('DATAINICIAL',DateToStr(DataInicial));
      V('DATAFINAL',DateToStr(DataFinal));
      case Numero of
        01: V('NUMDOCTO',NUMDOCTO);
        02: begin V('PRO_CODIGO',Cod(PRO_CODIGO)); V('PRO_NOME',PRO_NOME); end;
        03: begin V('FAM_CODIGO',Cod(FAM_CODIGO)); V('FAM_DESCRICAO',FAM_DESCRICAO); end;
        04: begin V('GRU_CODIGO',Cod(GRU_CODIGO)); V('GRU_DESCRICAO',GRU_DESCRICAO); end;
      end;

      Retorno:=TJSONObject.Create;
      Retorno.AddPair('erro','N');
      Retorno.AddPair('msg',ExportarRelatorioBase64(Rel,FormEstoqueFast.frxPDFExport1));
      Result:=Retorno;
    finally
      FreeAndNil(FormEstoqueFast);
      if Assigned(Usuario) then FreeAndNil(Usuario);
    end;

  except on ex:Exception do
    begin
      FormMain.Logar(PrefixLog+'(rel'+Format('%.2d',[Numero])+') exception: '+ex.Message);
      Retorno:=TJSONObject.Create;
      Retorno.AddPair('erro','S');
      Retorno.AddPair('token','valido');
      Retorno.AddPair('msg',ex.Message);
      Result:=Retorno;
    end;
  end;
end;

end.
