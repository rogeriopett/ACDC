//Atualizacoes:
//2026.12.09 - Criada: gerar os boletos das contas a receber da NF-e (GerarBoletos1Click do FormNfe e FormNfeGerarBoletos do Firenet).
unit NfeGerarBoletos;

//##############################################################################
// Boletos das contas a receber da NF-e (REE_NUMDOCTO = NFE-<codigo>/n, em    //
// aberto), port do FormNfeGerarBoletos do Firenet. So NF-e finalizada (nao   //
// em aberto, cancelada nem inutilizada).                                     //
// Ops de firenet/nfes:                                                       //
// - boletosreceber (livre): as contas a receber em aberto da nota, com a     //
//   quantidade de boletos que cada uma ja teve (BOLETOS), o TOTAL e a conta  //
//   padrao (CPG_CONTA da condicao da nota, como o FormCreate do Firenet).    //
// - gerarboletos (registrada): CONTA, INDIVIDUAL (S = um boleto por conta a  //
//   receber; N = um boleto so, com VENCIMENTO e JUROSAPOS aaaa-mm-dd),       //
//   DIAUTIL (S: no individual, vencimento no sabado/domingo passa para a     //
//   segunda) e REGERAR (S: confirma gerar de novo quando alguma conta a      //
//   receber ja teve boleto, a pergunta do Firenet). Os boletos sao criados   //
//   pelo CriarBoleto do BoletosComum (dados do cliente, padroes da conta,    //
//   itens, REE_BOLETO/REE_CONTA e nosso numero/barras/linha). Devolve os     //
//   boletos gerados nas colunas da op selecao de firenet/boletos, para o     //
//   Angus abrir o registro na API do banco e o imprimir/enviar, como o       //
//   Firenet abria o FormBoletosAPIRegistro e o FormBoletosSelecionar.        //
//##############################################################################

interface

uses System.SysUtils, System.JSON, Horse, DataModFirenet;

function BoletosReceber(DM: TDMFirenet; Req: THorseRequest): TJSONObject;
function GerarBoletos(DM: TDMFirenet; Req: THorseRequest): TJSONObject;

implementation
uses System.StrUtils, DataSet.Serialize, Main, Funcoes, BoletosComum;

const
  PrefixLog='FIRENET.NFE.BOLETOS: ';

type
  TReceberNfe = record
    Codigo, ParcelaNum, ParcelaQtde, Boletos: Integer;
    NumDocto: String;
    Vencimento: TDate;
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

procedure AbrirNfeFinalizada(DM: TDMFirenet; Codigo: Integer);
begin
  if Codigo=0 then raise Exception.Create('NF-e não informada.');
  DM.TBNfe.Close;
  DM.TBNfe.ParamByName('codigo').AsInteger:=Codigo;
  DM.TBNfe.Open;
  if DM.TBNfe.IsEmpty then raise Exception.Create('NF-e não encontrada.');
  if DM.TBNfeNFE_STATUS.Value='A' then raise Exception.Create('NF-e não finalizada.');
  if DM.TBNfeNFE_STATUS.Value='C' then raise Exception.Create('NF-e cancelada.');
  if DM.TBNfeNFE_STATUS.Value='I' then raise Exception.Create('NF-e inutilizada.');
end;

procedure AbrirReceber(DM: TDMFirenet; Nfe: Integer);
//contas a receber em aberto da nota, como a QYReceber do GerarBoletos1Click (BOLETOS = boletos que a conta ja teve).
begin
  DM.Query1.Close;
  DM.Query1.SQL.Text:='select REE_CODIGO, REE_NUMDOCTO, REE_PARCELANUM, REE_PARCELAQTDE, REE_DTVENCIMENTO, REE_VALOR, REE_VALORACESSORIAS, '+
    'REE_CONTA, REE_BOLETO, CLI_NOME, (select count(*) from BOLETOSITENS where BOI_RECEBER=REE_CODIGO) as BOLETOS '+
    'from RECEBER left join CLIENTES on REE_CLIENTE=CLI_CODIGO '+
    'where REE_NUMDOCTO like :documento and REE_STATUS=''A'' order by REE_NUMDOCTO, REE_DTVENCIMENTO';
  DM.Query1.ParamByName('documento').AsString:='NFE-'+Nfe.ToString+'/%';
  DM.Query1.Open;
end;

function BoletosReceber(DM: TDMFirenet; Req: THorseRequest): TJSONObject;
//op boletosreceber: NFE_CODIGO.
var
  NFE_CODIGO: Integer;
  Total: Extended;
  Dados: TJSONObject;
begin
  try
    NFE_CODIGO:=SoNumeros(Req.ContentFields.Field('NFE_CODIGO').AsString);
    AbrirNfeFinalizada(DM,NFE_CODIGO);
    AbrirReceber(DM,NFE_CODIGO);
    Total:=0;
    while not DM.Query1.Eof do
    begin
      Total:=Total+DM.Query1.FieldByName('REE_VALOR').AsExtended+DM.Query1.FieldByName('REE_VALORACESSORIAS').AsExtended;
      DM.Query1.Next;
    end;
    DM.Query1.First;
    Dados:=TJSONObject.Create;
    Result:=TJSONObject.Create;
    Result.AddPair('erro','N');
    Result.AddPair('msg',Dados);
    Dados.AddPair('RECEBER',DM.Query1.ToJSONArray);
    Dados.AddPair('TOTAL',TJSONNumber.Create(Total));
    DM.Query1.Close;

    //conta padrao: a da condicao de pagamento da nota (FormCreate do FormNfeGerarBoletos).
    DM.Query1.SQL.Text:='select CPG_CONTA, CON_NOME from CONDICOES left join CONTAS on CPG_CONTA=CON_CODIGO where CPG_CODIGO=:condicao';
    DM.Query1.ParamByName('condicao').AsInteger:=DM.TBNfeNFE_CONDICAO.Value;
    DM.Query1.Open;
    if (not DM.Query1.IsEmpty) and (not DM.Query1.FieldByName('CPG_CONTA').IsNull) then
    begin
      Dados.AddPair('CON_CODIGO',TJSONNumber.Create(DM.Query1.FieldByName('CPG_CONTA').AsInteger));
      Dados.AddPair('CON_NOME',DM.Query1.FieldByName('CON_NOME').AsString);
    end;
    DM.Query1.Close;
    DM.TBNfe.Close;
  except on ex:Exception do
    begin
      FormMain.Logar(PrefixLog+'(boletosreceber) exception: '+ex.Message);
      Result:=RetornoErro(ex.Message);
    end;
  end;
end;

function GerarBoletos(DM: TDMFirenet; Req: THorseRequest): TJSONObject;
//op gerarboletos: NFE_CODIGO, CONTA, INDIVIDUAL, DIAUTIL, VENCIMENTO, JUROSAPOS e REGERAR (BitBtn3Click do FormNfeGerarBoletos).
var
  NFE_CODIGO, Conta, I, Boleto: Integer;
  Individual, DiaUtil, Regerar, JaGerou: Boolean;
  Vencimento, JurosApos: TDate;
  Contas: TArray<TReceberNfe>;
  Item: TReceberNfe;
  Codigos: TArray<Integer>;
  Gerados, Observacoes, Apelido, NomeConta: String;
  Dados: TJSONObject;
begin
  Gerados:='';
  try
    NFE_CODIGO:=SoNumeros(Req.ContentFields.Field('NFE_CODIGO').AsString);
    Conta:=SoNumeros(Req.ContentFields.Field('CONTA').AsString);
    Individual:=UpperCase(Trim(Req.ContentFields.Field('INDIVIDUAL').AsString))<>'N';
    DiaUtil:=UpperCase(Trim(Req.ContentFields.Field('DIAUTIL').AsString))='S';
    Regerar:=UpperCase(Trim(Req.ContentFields.Field('REGERAR').AsString))='S';
    AbrirNfeFinalizada(DM,NFE_CODIGO);

    if Conta=0 then raise Exception.Create('Selecione a conta bancária.');
    DM.Query1.Close;
    DM.Query1.SQL.Text:='select CON_NOME from CONTAS where CON_CODIGO=:conta';
    DM.Query1.ParamByName('conta').AsInteger:=Conta;
    DM.Query1.Open;
    if DM.Query1.IsEmpty then raise Exception.Create('Conta '+Conta.ToString+' não encontrada.');
    NomeConta:=DM.Query1.FieldByName('CON_NOME').AsString;
    DM.Query1.Close;

    if not Individual then
    begin
      if (Trim(Req.ContentFields.Field('VENCIMENTO').AsString)='') or (Trim(Req.ContentFields.Field('JUROSAPOS').AsString)='') then
      raise Exception.Create('Informe o vencimento e a data dos juros do boleto.');
      Vencimento:=Req.ContentFields.Field('VENCIMENTO').AsDate;
      JurosApos:=Req.ContentFields.Field('JUROSAPOS').AsDate;
    end;

    //contas a receber em aberto da nota (a query e reaproveitada pelo CriarBoleto, entao fica num array).
    AbrirReceber(DM,NFE_CODIGO);
    JaGerou:=False;
    while not DM.Query1.Eof do
    begin
      Item.Codigo:=DM.Query1.FieldByName('REE_CODIGO').AsInteger;
      Item.NumDocto:=DM.Query1.FieldByName('REE_NUMDOCTO').AsString;
      Item.ParcelaNum:=DM.Query1.FieldByName('REE_PARCELANUM').AsInteger;
      Item.ParcelaQtde:=DM.Query1.FieldByName('REE_PARCELAQTDE').AsInteger;
      Item.Vencimento:=DM.Query1.FieldByName('REE_DTVENCIMENTO').AsDateTime;
      Item.Boletos:=DM.Query1.FieldByName('BOLETOS').AsInteger;
      if Item.Boletos>0 then JaGerou:=True;
      Contas:=Contas+[Item];
      DM.Query1.Next;
    end;
    DM.Query1.Close;
    if Length(Contas)=0 then
    raise Exception.Create('Nenhuma conta a receber em aberto desta NF-e para gerar boleto.');
    if JaGerou and not Regerar then
    raise Exception.Create('Já foram gerados boletos desta NF-e. Confirme para gerar novamente.');

    Apelido:=ApelidoUsuario(Req);
    FormMain.Logar(PrefixLog+'(gerarboletos) NF-e '+NFE_CODIGO.ToString+', conta '+Conta.ToString+', '+IfThen(Individual,'individuais','coletivo'));
    try
      if Individual then
      begin
        //um boleto por conta a receber, com o vencimento dela.
        for I:=0 to High(Contas) do
        begin
          Vencimento:=Contas[I].Vencimento;
          if DiaUtil then
          begin
            if DayOfWeek(Vencimento)=1 then Vencimento:=Vencimento+1 else //domingo.
            if DayOfWeek(Vencimento)=7 then Vencimento:=Vencimento+2;     //sabado.
          end;
          Observacoes:='BOLETO REFERENTE AO DOCUMENTO '+Contas[I].NumDocto;
          if Contas[I].ParcelaQtde>1 then
          Observacoes:=Observacoes+' - Parcela '+Contas[I].ParcelaNum.ToString+' de '+Contas[I].ParcelaQtde.ToString;
          Boleto:=CriarBoleto(DM,[Contas[I].Codigo],Conta,Vencimento,Vencimento+1,Observacoes,Apelido);
          Gerados:=Gerados+','+Boleto.ToString;
        end;
      end else
      begin
        //um boleto so com todas as contas a receber, nas datas informadas.
        Observacoes:='BOLETO REFERENTE AO(S) DOCUMENTO(S)';
        SetLength(Codigos,Length(Contas));
        for I:=0 to High(Contas) do
        begin
          Codigos[I]:=Contas[I].Codigo;
          Observacoes:=Observacoes+' '+Contas[I].NumDocto;
        end;
        Boleto:=CriarBoleto(DM,Codigos,Conta,Vencimento,JurosApos,Observacoes,Apelido);
        Gerados:=Gerados+','+Boleto.ToString;
      end;
    except on ex:Exception do
      begin
        if Gerados<>'' then
        raise Exception.Create(ex.Message+' Boletos já gerados: '+Copy(Gerados,2,MaxInt)+'.');
        raise;
      end;
    end;
    Delete(Gerados,1,1); //tira a primeira virgula.

    //os boletos gerados, nas colunas da op selecao de firenet/boletos (os codigos sao numeros do generator).
    DM.Query1.Close;
    DM.Query1.SQL.Text:='select BOL_CODIGO, BOL_CLIENTE, BOL_CONTA, BOL_DTVENCIMENTO, BOL_NOME, BOL_STATUS, BOL_VALORTOTAL, '+
                        'CON_BANCO, CON_NOME from BOLETOS left join CONTAS on BOL_CONTA=CON_CODIGO '+
                        'where BOL_CODIGO in ('+Gerados+') order by BOL_NOME, BOL_DTVENCIMENTO';
    DM.Query1.Open;
    Dados:=TJSONObject.Create;
    Dados.AddPair('BOLETOS',DM.Query1.ToJSONArray);
    Dados.AddPair('CON_CODIGO',TJSONNumber.Create(Conta));
    Dados.AddPair('CON_NOME',NomeConta);
    DM.Query1.Close;
    DM.TBNfe.Close;

    Result:=TJSONObject.Create;
    Result.AddPair('erro','N');
    Result.AddPair('msg',Dados);
  except on ex:Exception do
    begin
      FormMain.Logar(PrefixLog+'(gerarboletos) exception: '+ex.Message);
      Result:=RetornoErro(ex.Message);
    end;
  end;
end;

end.
