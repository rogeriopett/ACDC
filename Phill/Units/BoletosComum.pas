//Atualizacoes:
//2026.12.01 - Criada: rotinas comuns dos boletos usadas pelo cadastro (Firenet.Boletos) e pela API dos bancos (Firenet.BoletosAPI):
//             baixa do boleto com as contas a receber e o fluxo de caixa, resultado das operacoes da API e a linha digitavel formatada.
//2026.12.01 - CriarBoletoReceber: boleto individual de uma conta a receber (CriarBoleto do FormMensalidadesGerar do Firenet).
//2026.12.09 - CriarBoleto: boleto de uma ou varias contas a receber, na conta e nas datas informadas, marcando REE_BOLETO e REE_CONTA
//             (BitBtn3Click do FormNfeGerarBoletos do Firenet). O CriarBoletoReceber (mensalidades) passou a usar ele.
unit BoletosComum;

interface

uses System.SysUtils, System.JSON, DataModFirenet;

procedure BaixarBoleto(DM: TDMFirenet; Codigo: Integer; DataPagamento: TDate; ValorPago: Extended; Vendedor: Integer; const Apelido: String);
function ResultadoAPI(Codigo, Cliente: Integer; const Nome, Status, Situacao, Mensagem: String; ValorPago: Extended): TJSONObject;
function ResultadoBoleto(DM: TDMFirenet; const Situacao, Mensagem: String; ValorPago: Extended): TJSONObject;
function FormatarLinhaDigitavel(const Valor: String): String;
function SoDigitos(const Valor: String): String;
function ColunasCertificadoAPI(DM: TDMFirenet): Boolean;
function CriarBoletoReceber(DM: TDMFirenet; Receber: Integer; const Apelido: String): Integer;
function CriarBoleto(DM: TDMFirenet; const Receberes: array of Integer; Conta: Integer; Vencimento, JurosApos: TDate;
  const Observacoes, Apelido: String): Integer;

implementation
uses Data.DB, System.StrUtils, FuncoesFirenet, BoletosCalculos;

procedure BaixarBoleto(DM: TDMFirenet; Codigo: Integer; DataPagamento: TDate; ValorPago: Extended; Vendedor: Integer; const Apelido: String);
//BaixarBoleto1Click do FormBoletos e as LiquidacaoXxx do FormBoletosAPIRegistro: baixa o boleto e as contas a receber dele
//(a primeira recebe a diferenca se o valor pago for maior) e lanca a entrada no fluxo de caixa.
//Vendedor 0 = vendedor da primeira conta a receber (quem chama tenta antes o da tela e o do usuario). Gera excecao se nao puder baixar.
var
  ValorConta: Extended;
  Primeira: Boolean;
begin
  DM.TBBoletos.Close;
  DM.TBBoletos.ParamByName('codigo').AsInteger:=Codigo;
  DM.TBBoletos.Open;
  if DM.TBBoletos.IsEmpty then raise Exception.Create('Boleto não encontrado.');
  if DM.TBBoletosBOL_STATUS.Value='B' then raise Exception.Create('Boleto já baixado.');
  if DM.TBBoletosBOL_STATUS.Value='C' then raise Exception.Create('Não é possível baixar um boleto cancelado.');

  //verifica se tem alguma conta a receber ja baixada.
  DM.TBBoletosItens.Close;
  DM.TBBoletosItens.ParamByName('BOL_CODIGO').AsInteger:=Codigo;
  DM.TBBoletosItens.Open;
  DM.TBBoletosItens.First;
  while not DM.TBBoletosItens.Eof do
  begin
    if (DM.TBBoletosItensREE_STATUS.Value='B') or (DM.TBBoletosItensREE_STATUS.Value='P') then
    raise Exception.Create('Já existe uma ou mais contas a receber baixadas ou pré-baixadas neste boleto. '+
                           'As contas a receber que compõem um boleto devem ser baixadas somente através do boleto.');
    DM.TBBoletosItens.Next;
  end;

  if Vendedor=0 then
  begin
    DM.TBBoletosItens.First;
    if not DM.TBBoletosItens.IsEmpty then
    Vendedor:=DM.TBBoletosItensREE_VENDEDOR.Value;
  end;
  if Vendedor=0 then
  raise Exception.Create('Informe o vendedor do lançamento no fluxo de caixa.');

  if ValorPago<=0 then
  ValorPago:=DM.TBBoletosBOL_VALORTOTAL.AsExtended;

  //marca boleto como baixado.
  try
    DM.TBBoletos.Edit;
    DM.TBBoletosBOL_DTPAGAMENTO.Value:=DataPagamento;
    DM.TBBoletosBOL_VALORPAGO.AsExtended:=ValorPago;
    DM.TBBoletosBOL_STATUS.Value:='B';
    DM.TBBoletosBOL_BAIXADOPOR.Value:=Apelido;
    PrepararBoleto(DM,Apelido);
    DM.TBBoletos.Post;
  except
    if DM.TBBoletos.State in [dsInsert, dsEdit] then DM.TBBoletos.Cancel;
    raise;
  end;

  //baixa cada conta a receber com o valor pago = valor.
  Primeira:=True;
  DM.TBBoletosItens.First;
  while not DM.TBBoletosItens.Eof do
  begin
    DM.TBReceber.Close;
    DM.TBReceber.ParamByName('codigo').AsInteger:=DM.TBBoletosItensBOI_RECEBER.Value;
    DM.TBReceber.Open;

    ValorConta:=DM.TBReceberREE_VALOR.AsExtended;
    //se o valor pago e maior que o total do boleto, soma a diferenca na primeira conta a receber.
    if Primeira and (DM.TBBoletosBOL_VALORTOTAL.AsExtended < DM.TBBoletosBOL_VALORPAGO.AsExtended) then
    ValorConta:=ValorConta + (DM.TBBoletosBOL_VALORPAGO.AsExtended - DM.TBBoletosBOL_VALORTOTAL.AsExtended);
    Primeira:=False;

    DM.Query1.Close;
    DM.Query1.SQL.Clear;
    DM.Query1.SQL.Add(
      'update RECEBER set REE_BAIXADOPOR=:usuario, REE_CONTA=:conta, REE_DTPAGAMENTO=:dtpagamento, REE_STATUS=:status, '+
      'REE_TIPOBAIXA=:tipobaixa, REE_VALORPAGO=:valorpago, REE_NOVOCODIGO=null where REE_CODIGO=:codigo');
    DM.Query1.ParamByName('usuario').AsString:=Apelido;
    DM.Query1.ParamByName('conta').AsInteger:=DM.TBBoletosBOL_CONTA.Value;
    DM.Query1.ParamByName('dtpagamento').AsDate:=DM.TBBoletosBOL_DTPAGAMENTO.Value;
    DM.Query1.ParamByName('status').AsString:='B';
    DM.Query1.ParamByName('tipobaixa').AsString:='T';
    DM.Query1.ParamByName('valorpago').AsFMTBCD:=ValorConta;
    DM.Query1.ParamByName('codigo').AsInteger:=DM.TBBoletosItensBOI_RECEBER.Value;
    DM.Query1.ExecSQL;
    DM.TBBoletosItens.Next;
  end;
  DM.TBReceber.Close;
  DM.TBBoletosItens.Close;

  //faz o lancamento no fluxo de caixa.
  if not LancarFluxoCaixa(DM,DM.TBBoletosBOL_VALORPAGO.AsExtended,DM.TBBoletosBOL_CONTA.Value,Vendedor,DM.TBBoletosBOL_CLIENTE.Value,0,
                          DM.TBBoletosBOL_NOME.Value,'','E','BAIXA BOLETO '+Codigo.ToString,'BOLETOS','BOLETO','BOL-'+Codigo.ToString,Apelido) then
  raise Exception.Create('O boleto foi baixado, mas não foi possível lançar a entrada no fluxo de caixa.');
end;

function ResultadoAPI(Codigo, Cliente: Integer; const Nome, Status, Situacao, Mensagem: String; ValorPago: Extended): TJSONObject;
//uma linha da grade de resultados (TBResultados do FormBoletosAPIRegistro). Situacao = situacao do boleto no banco.
begin
  Result:=TJSONObject.Create;
  Result.AddPair('BOL_CODIGO',TJSONNumber.Create(Codigo));
  Result.AddPair('BOL_CLIENTE',TJSONNumber.Create(Cliente));
  Result.AddPair('BOL_NOME',Nome);
  Result.AddPair('BOL_STATUS',Status);
  Result.AddPair('VALORPAGO',TJSONNumber.Create(ValorPago));
  Result.AddPair('SITUACAO',Situacao);
  Result.AddPair('MENSAGEM',Mensagem);
end;

function ResultadoBoleto(DM: TDMFirenet; const Situacao, Mensagem: String; ValorPago: Extended): TJSONObject;
//resultado com os dados do boleto aberto na TBBoletos.
begin
  Result:=ResultadoAPI(DM.TBBoletosBOL_CODIGO.Value,DM.TBBoletosBOL_CLIENTE.Value,DM.TBBoletosBOL_NOME.Value,
                       DM.TBBoletosBOL_STATUS.Value,Situacao,Mensagem,ValorPago);
end;

function FormatarLinhaDigitavel(const Valor: String): String;
//FormatarString('LINHADIGITAVEL') do Firenet: 00000.00000 00000.000000 00000.000000 0 00000000000000.
var D: String;
begin
  D:=SoDigitos(Valor);
  if Length(D)<>47 then Exit(Valor);
  Result:=Copy(D,1,5)+'.'+Copy(D,6,5)+' '+Copy(D,11,5)+'.'+Copy(D,16,6)+' '+Copy(D,22,5)+'.'+Copy(D,27,6)+' '+Copy(D,33,1)+' '+Copy(D,34,14);
end;

function SoDigitos(const Valor: String): String;
var C: Char;
begin
  Result:='';
  for C in Valor do
  if CharInSet(C,['0'..'9']) then Result:=Result+C;
end;

function ColunasCertificadoAPI(DM: TDMFirenet): Boolean;
//CON_CERTIFICADOCRT e CON_CERTIFICADOKEY (certificado e chave da API do banco, em PEM) ainda podem nao existir na base da empresa.
begin
  DM.Query1.Close;
  DM.Query1.SQL.Clear;
  DM.Query1.SQL.Add('select count(*) from RDB$RELATION_FIELDS where RDB$RELATION_NAME=''CONTAS'' '+
    'and RDB$FIELD_NAME in (''CON_CERTIFICADOCRT'', ''CON_CERTIFICADOKEY'')');
  DM.Query1.Open;
  Result:=DM.Query1.Fields[0].AsInteger=2;
  DM.Query1.Close;
end;

function CriarBoletoReceber(DM: TDMFirenet; Receber: Integer; const Apelido: String): Integer;
//CriarBoleto do FormMensalidadesGerar do Firenet: boleto individual para a conta a receber, na conta (CONTAS) e com as datas da propria
//conta a receber e a descricao dela nas observacoes. Devolve o BOL_CODIGO. Gera excecao se nao puder criar.
var
  Conta: Integer;
  Vencimento, JurosApos: TDate;
  Descricao: String;
begin
  DM.Query1.Close;
  DM.Query1.SQL.Clear;
  DM.Query1.SQL.Add('select REE_CONTA, REE_DESCRICAO, REE_DTVENCIMENTO, REE_DTJUROSAPOS, REE_STATUS, REE_BOLETO from RECEBER where REE_CODIGO=:codigo');
  DM.Query1.ParamByName('codigo').AsInteger:=Receber;
  DM.Query1.Open;
  if DM.Query1.IsEmpty then
  raise Exception.Create('Conta a receber '+Receber.ToString+' não encontrada.');
  if DM.Query1.FieldByName('REE_STATUS').AsString<>'A' then
  raise Exception.Create('A conta a receber '+Receber.ToString+' não está em aberto.');
  if not DM.Query1.FieldByName('REE_BOLETO').IsNull then
  raise Exception.Create('A conta a receber '+Receber.ToString+' já tem boleto.');
  Conta:=DM.Query1.FieldByName('REE_CONTA').AsInteger;
  Vencimento:=DM.Query1.FieldByName('REE_DTVENCIMENTO').AsDateTime; //pega da conta a receber.
  JurosApos:=DM.Query1.FieldByName('REE_DTJUROSAPOS').AsDateTime;   //pega da conta a receber.
  Descricao:=DM.Query1.FieldByName('REE_DESCRICAO').AsString;
  DM.Query1.Close;

  Result:=CriarBoleto(DM,[Receber],Conta,Vencimento,JurosApos,Descricao,Apelido);
end;

function CriarBoleto(DM: TDMFirenet; const Receberes: array of Integer; Conta: Integer; Vencimento, JurosApos: TDate;
  const Observacoes, Apelido: String): Integer;
//Boleto das contas a receber (uma = boleto individual; varias = boleto coletivo), com os dados do cliente da primeira e os padroes
//da conta bancaria (CONTAS). Inclui as contas como itens, marca REE_BOLETO e REE_CONTA (BitBtn3Click do FormNfeGerarBoletos do Firenet)
//e calcula total, nosso numero, barras e linha digitavel. Devolve o BOL_CODIGO. Nao confere se a conta a receber ja tem boleto: quem
//chama decide (a NF-e permite gerar de novo, como no Firenet). Gera excecao se nao puder criar.
const
  //campos do boleto que vem da conta: BOL_xxx = CON_xxx.
  DaConta: array[0..23] of String = ('BAIXACODIGO','CARTEIRA','CARTEIRACOD','CONVENIO','DIASBAIXA','DIASPROTESTO','ESPECIE','ESPECIEDOC',
    'INSTRUCAO1','INSTRUCAO2','INSTRUCAO3','INSTRUCAO4','INSTRUCAO5','LOCALPAGTO','MODALIDADE','MORACODIGO','MORAJUROS','MORATIPO',
    'MULTA','MULTATIPO','PROTESTOCODIGO','PROTESTOTIPO','VALORBOLETO','DESCONTOTIPO');
  //campos do join da conta que o PrepararBoleto usa (CON_xxx do boleto = CON_xxx da conta), como o SetarConta do Firenet.Boletos.
  DoBanco: array[0..12] of String = ('AGENCIA','AGENCIADIGITO','BANCO','CEDENTE','CEDENTEDIGITO','CEDENTENOME','CONTA','CONTADIGITO',
    'NOME','NOSSONUMDIGITOS','NOSSONUMFORMATAR','TIPOCOBRANCA','VALORBOLETO');
  //campos do boleto que vem do cliente: BOL_xxx = CLI_xxx.
  DoCliente: array[0..10] of String = ('BAIRRO','CEP','CIDADE','CNPJ','COMPLEMENTO','CPF','ENDERECO','ESTADO','NOME','NUMERO','TIPOPESSOA');
var
  Campo, Colunas: String;
  Receber: Integer;
begin
  if Length(Receberes)=0 then
  raise Exception.Create('Nenhuma conta a receber para o boleto.');

  //cliente da primeira conta a receber.
  DM.Query1.Close;
  DM.Query1.SQL.Clear;
  DM.Query1.SQL.Add('select REE_CLIENTE, CLI_BAIRRO, CLI_CEP, CLI_CIDADE, CLI_CNPJ, CLI_COMPLEMENTO, CLI_CPF, CLI_ENDERECO, CLI_ESTADO, '+
    'CLI_NOME, CLI_NUMERO, CLI_TIPOPESSOA from RECEBER left join CLIENTES on REE_CLIENTE=CLI_CODIGO where REE_CODIGO=:codigo');
  DM.Query1.ParamByName('codigo').AsInteger:=Receberes[0];
  DM.Query1.Open;
  if DM.Query1.IsEmpty then
  raise Exception.Create('Conta a receber '+Receberes[0].ToString+' não encontrada.');

  DM.TBBoletos.Close;
  DM.TBBoletos.ParamByName('codigo').AsInteger:=-1;
  DM.TBBoletos.Open;
  DM.TBBoletos.Insert;
  try
    //padroes do AfterInsert da TBBoletos do Firenet (DataMod2), os mesmos do Inserir do Firenet.Boletos.
    DM.TBBoletosBOL_ACEITE.Value:='N';
    DM.TBBoletosBOL_DESCPORC.AsExtended:=0;
    DM.TBBoletosBOL_DESCTIPO.Value:='0 - SEM DESCONTO';
    DM.TBBoletosBOL_DESCVALOR.AsExtended:=0;
    DM.TBBoletosBOL_DIASBAIXA.Value:=0;
    DM.TBBoletosBOL_DIASPROTESTO.Value:=0;
    DM.TBBoletosBOL_DTCADASTRO.Value:=Date;
    DM.TBBoletosBOL_HRCADASTRO.Value:=Time;
    DM.TBBoletosBOL_GEROUREMESSA.Value:='N';
    DM.TBBoletosBOL_MORAJUROS.AsExtended:=0;
    DM.TBBoletosBOL_MULTA.AsExtended:=0;
    DM.TBBoletosBOL_STATUS.Value:='A';
    DM.TBBoletosBOL_VALORBOLETO.AsExtended:=0;
    DM.TBBoletosBOL_VALORITENS.AsExtended:=0;
    DM.TBBoletosBOL_VALORJUROS.AsExtended:=0;
    DM.TBBoletosBOL_VALORMULTA.AsExtended:=0;
    DM.TBBoletosBOL_VALORPAGO.AsExtended:=0;
    DM.TBBoletosBOL_VALORTOTAL.AsExtended:=0;

    //cliente, datas e observacoes.
    DM.TBBoletosBOL_CLIENTE.Value:=DM.Query1.FieldByName('REE_CLIENTE').AsInteger;
    for Campo in DoCliente do
      DM.TBBoletos.FieldByName('BOL_'+Campo).Value:=DM.Query1.FieldByName('CLI_'+Campo).Value;
    DM.TBBoletosBOL_DTVENCIMENTO.AsDateTime:=Vencimento;
    DM.TBBoletosBOL_DTJUROSAPOS.AsDateTime:=JurosApos;
    if Observacoes<>'' then DM.TBBoletosBOL_OBSERVACOES.AsString:=Observacoes;
    DM.Query1.Close;

    //padroes da conta.
    DM.Query1.SQL.Clear;
    //so as colunas usadas (a CONTAS tem os BLOBs do certificado da API).
    Colunas:='BAN_NOME';
    for Campo in DaConta do Colunas:=Colunas+', CON_'+Campo;
    for Campo in DoBanco do
      if IndexStr(Campo,DaConta)<0 then Colunas:=Colunas+', CON_'+Campo;
    DM.Query1.SQL.Add('select '+Colunas+' from CONTAS left join BANCOS on CON_BANCO=BAN_CODIGO where CON_CODIGO=:codigo');
    DM.Query1.ParamByName('codigo').AsInteger:=Conta;
    DM.Query1.Open;
    if DM.Query1.IsEmpty then
    raise Exception.Create('Conta '+Conta.ToString+' não encontrada.');
    DM.TBBoletosBOL_CONTA.Value:=Conta;
    for Campo in DaConta do
      DM.TBBoletos.FieldByName('BOL_'+Campo).Value:=DM.Query1.FieldByName('CON_'+Campo).Value;
    for Campo in DoBanco do
      DM.TBBoletos.FieldByName('CON_'+Campo).Value:=DM.Query1.FieldByName('CON_'+Campo).Value;
    DM.TBBoletosBAN_NOME.AsString:=DM.Query1.FieldByName('BAN_NOME').AsString;
    DM.Query1.Close;
    if DM.TBBoletosBOL_DIASBAIXA.IsNull then DM.TBBoletosBOL_DIASBAIXA.Value:=0;
    if DM.TBBoletosBOL_DIASPROTESTO.IsNull then DM.TBBoletosBOL_DIASPROTESTO.Value:=0;
    if DM.TBBoletosBOL_VALORBOLETO.IsNull then DM.TBBoletosBOL_VALORBOLETO.AsExtended:=0;

    PrepararBoleto(DM,Apelido);
    DM.TBBoletos.Post; //o codigo vem do GEN_BOLETOS (InsertSQL do UPBoletos, com RETURNING).
  except
    if DM.TBBoletos.State in [dsInsert, dsEdit] then DM.TBBoletos.Cancel;
    raise;
  end;
  Result:=DM.TBBoletosBOL_CODIGO.Value;

  //itens do boleto.
  DM.TBBoletosItens.Close;
  DM.TBBoletosItens.ParamByName('BOL_CODIGO').AsInteger:=Result;
  DM.TBBoletosItens.Open;
  for Receber in Receberes do
  begin
    DM.TBBoletosItens.Insert;
    try
      DM.TBBoletosItensBOI_BOLETO.Value:=Result;
      DM.TBBoletosItensBOI_RECEBER.Value:=Receber;
      DM.TBBoletosItens.Post;
    except
      if DM.TBBoletosItens.State in [dsInsert, dsEdit] then DM.TBBoletosItens.Cancel;
      raise;
    end;

    //atualiza o contas a receber com o codigo do boleto gerado e a conta.
    DM.Query1.Close;
    DM.Query1.SQL.Clear;
    DM.Query1.SQL.Add('update RECEBER set REE_BOLETO=:boleto, REE_CONTA=:conta where REE_CODIGO=:codigo');
    DM.Query1.ParamByName('boleto').AsInteger:=Result;
    DM.Query1.ParamByName('conta').AsInteger:=Conta;
    DM.Query1.ParamByName('codigo').AsInteger:=Receber;
    DM.Query1.ExecSQL;
  end;
  DM.TBBoletosItens.Close;

  //AfterPost da TBBoletosItens do Firenet (CalcularTotaisBoleto(True)): total, nosso numero, barras e linha com o codigo do boleto.
  DM.TBBoletos.Close;
  DM.TBBoletos.ParamByName('codigo').AsInteger:=Result;
  DM.TBBoletos.Open;
  DM.TBBoletos.Edit;
  try
    PrepararBoleto(DM,Apelido);
    DM.TBBoletos.Post;
  except
    if DM.TBBoletos.State in [dsInsert, dsEdit] then DM.TBBoletos.Cancel;
    raise;
  end;
  DM.TBBoletos.Close;
end;

end.
