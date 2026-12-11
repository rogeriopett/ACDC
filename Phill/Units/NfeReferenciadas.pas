//Atualizacoes:
//2026.12.09 - Criada: notas referenciadas da NF-e (aba Notas Referenciadas do FormNfe e FormNfeReferenciadas do Firenet), ops de firenet/nfes.
unit NfeReferenciadas;

//##############################################################################
// Notas referenciadas da NF-e (tabela NFEREF), port da aba Notas             //
// Referenciadas do FormNfe e do FormNfeReferenciadas do Firenet. Grava pela  //
// TBNfeRef (MasterSource = DSNfe, sem eventos: o AfterInsert do Firenet,     //
// NFR_NFE, esta aqui). Tipos: CF (cupom fiscal), CTE, NF (modelo 1/1A ou 2), //
// NFE (NF-e/NFC-e) e NFP (nota do produtor). Os campos que nao sao do tipo   //
// sao gravados vazios (o DBComboBox1Click do Firenet limpava todos).         //
// Conferencias do FormCloseQuery do Firenet + as do leiaute da NF-e: chave   //
// com 44 numeros, digito verificador e modelo (55/65 na NFE, 57/67 no CTE),  //
// modelos de cada tipo, ano/mes (AAMM), UF, CNPJ ou CPF do produtor,         //
// referencia repetida e ate 500 por nota.                                    //
// So altera a NF-e em aberto e sem protocolo (ConferirNfeAberta).            //
// Ops: referenciadas (livre; lista), referenciadainserir,                    //
// referenciadaatualizar, referenciadaexcluir e referenciadaexcluirtodas      //
// (registradas; devolvem a lista) e referenciadalocalizar (livre: NF-e       //
// autorizadas, compras ou CT-e com chave, para escolher a chave de acesso,  //
// como os botoes NFe/Compra/CT-e do FormNfeReferenciadas).                   //
//##############################################################################

interface

uses System.SysUtils, System.JSON, Horse, DataModFirenet;

function Referenciadas(DM: TDMFirenet; Req: THorseRequest; const Operacao: String): TJSONObject;
function ListaReferenciadas(DM: TDMFirenet): TJSONArray;

implementation
uses Data.DB, DataSet.Serialize, Main, Funcoes, Firenet.Nfes;

const
  PrefixLog='FIRENET.NFE.REFERENCIADAS: ';
  MaxReferenciadas=500;

type
  TReferenciada = record
    Tipo, Chave, AnoMes, Cnpj, Cpf, Ie, Modelo: String;
    Numero, Serie, Coo, Estado: Integer;
    TemSerie: Boolean;
  end;

function RetornoErro(const Msg: String): TJSONObject;
begin
  Result:=TJSONObject.Create;
  Result.AddPair('erro','S');
  Result.AddPair('token','valido');
  Result.AddPair('msg',Msg);
end;

function Digitos(const Texto: String): String;
var C: Char;
begin
  Result:='';
  for C in Texto do
  if CharInSet(C,['0'..'9']) then Result:=Result+C;
end;

function AlfaNumerico(const Texto: String): String;
//CNPJ alfanumerico e IE (aceita ISENTO): so letras e numeros, em maiusculas.
var C: Char;
begin
  Result:='';
  for C in UpperCase(Texto) do
  if CharInSet(C,['0'..'9','A'..'Z']) then Result:=Result+C;
end;

function FormatarCnpj(const Cnpj: String): String;
begin
  Result:=Copy(Cnpj,1,2)+'.'+Copy(Cnpj,3,3)+'.'+Copy(Cnpj,6,3)+'/'+Copy(Cnpj,9,4)+'-'+Copy(Cnpj,13,2);
end;

function FormatarCpf(const Cpf: String): String;
begin
  Result:=Copy(Cpf,1,3)+'.'+Copy(Cpf,4,3)+'.'+Copy(Cpf,7,3)+'-'+Copy(Cpf,10,2);
end;

function ChaveValida(const Chave: String): Boolean;
//digito verificador da chave de acesso (modulo 11, pesos 2 a 9 da direita para a esquerda).
var I, Peso, Soma, DV: Integer;
begin
  Result:=False;
  if Length(Chave)<>44 then Exit;
  Soma:=0;
  Peso:=2;
  for I:=43 downto 1 do
  begin
    Soma:=Soma+StrToInt(Chave[I])*Peso;
    Inc(Peso);
    if Peso>9 then Peso:=2;
  end;
  DV:=11-(Soma mod 11);
  if DV>=10 then DV:=0;
  Result:=DV=StrToInt(Chave[44]);
end;

function Campo(Req: THorseRequest; const Nome: String): String;
begin
  Result:=Trim(Req.ContentFields.Field(Nome).AsString);
end;

procedure AbrirNfe(DM: TDMFirenet; Codigo: Integer);
begin
  if Codigo=0 then raise Exception.Create('NF-e não informada.');
  DM.TBNfe.Close;
  DM.TBNfe.ParamByName('codigo').AsInteger:=Codigo;
  DM.TBNfe.Open;
  if DM.TBNfe.IsEmpty then raise Exception.Create('NF-e não encontrada.');
end;

function ListaReferenciadas(DM: TDMFirenet): TJSONArray;
//com a TBNfe aberta (MasterSource).
begin
  DM.TBNfeRef.Close;
  DM.TBNfeRef.Open;
  Result:=DM.TBNfeRef.ToJSONArray;
  DM.TBNfeRef.Close;
end;

function Lista(DM: TDMFirenet): TJSONObject;
begin
  Result:=TJSONObject.Create;
  Result.AddPair('erro','N');
  Result.AddPair('msg',ListaReferenciadas(DM));
end;

function LerReferenciada(Req: THorseRequest): TReferenciada;
begin
  Result.Tipo    :=UpperCase(Campo(Req,'NFR_TIPO'));
  Result.Chave   :=Digitos(Campo(Req,'NFR_CHAVEACESSO'));
  Result.AnoMes  :=Digitos(Campo(Req,'NFR_ANOMES'));
  Result.Cnpj    :=AlfaNumerico(Campo(Req,'NFR_CNPJEMITENTE'));
  Result.Cpf     :=Digitos(Campo(Req,'NFR_CPFEMITENTE'));
  Result.Ie      :=AlfaNumerico(Campo(Req,'NFR_IEEMITENTE'));
  Result.Modelo  :=UpperCase(Campo(Req,'NFR_MODELO'));
  Result.Numero  :=StrToIntDef(Digitos(Copy(Campo(Req,'NFR_NUMERO'),1,9)),0);
  Result.TemSerie:=Digitos(Campo(Req,'NFR_SERIE'))<>'';
  Result.Serie   :=StrToIntDef(Digitos(Copy(Campo(Req,'NFR_SERIE'),1,3)),0);
  Result.Coo     :=StrToIntDef(Digitos(Copy(Campo(Req,'NFR_COO'),1,9)),0);
  Result.Estado  :=StrToIntDef(Digitos(Copy(Campo(Req,'NFR_ESTADOCODIGO'),1,2)),0);
end;

procedure ConferirAnoMes(const AnoMes: String);
var Mes: Integer;
begin
  Mes:=StrToIntDef(Copy(AnoMes,3,2),0);
  if (Length(AnoMes)<>4) or (Mes<1) or (Mes>12) then
  raise Exception.Create('Informe o ano/mês da emissão no formato AAMM (ex.: 2612 para dezembro de 2026).');
end;

procedure ConferirReferenciada(DM: TDMFirenet; var R: TReferenciada; Codigo: Integer);
//Codigo = NFR_CODIGO do proprio registro na alteracao; 0 na inclusao. Deixa vazios os campos que nao sao do tipo.
var Repetida: Boolean;
begin
  if (R.Tipo<>'CF') and (R.Tipo<>'CTE') and (R.Tipo<>'NF') and (R.Tipo<>'NFE') and (R.Tipo<>'NFP') then
  raise Exception.Create('Tipo de documento inválido.');

  if (R.Tipo='NFE') or (R.Tipo='CTE') then
  begin
    R.AnoMes:=''; R.Cnpj:=''; R.Cpf:=''; R.Ie:=''; R.Modelo:='';
    R.Numero:=0; R.Serie:=0; R.TemSerie:=False; R.Coo:=0; R.Estado:=0;
    if Length(R.Chave)<>44 then
    raise Exception.Create('Informe a chave de acesso com 44 números.');
    if not ChaveValida(R.Chave) then
    raise Exception.Create('Chave de acesso inválida: o dígito verificador não confere.');
    if (R.Tipo='NFE') and (Copy(R.Chave,21,2)<>'55') and (Copy(R.Chave,21,2)<>'65') then
    raise Exception.Create('A chave informada não é de uma NF-e nem de uma NFC-e (modelo '+Copy(R.Chave,21,2)+').');
    if (R.Tipo='CTE') and (Copy(R.Chave,21,2)<>'57') and (Copy(R.Chave,21,2)<>'67') then
    raise Exception.Create('A chave informada não é de um CT-e (modelo '+Copy(R.Chave,21,2)+').');
    if R.Chave=Digitos(DM.TBNfeNFE_CHAVEACESSO.Value) then
    raise Exception.Create('A chave de acesso da NFe referenciada não pode ser igual a chave de acesso da NFe.');
  end else
  if R.Tipo='CF' then
  begin
    R.Chave:=''; R.AnoMes:=''; R.Cnpj:=''; R.Cpf:=''; R.Ie:='';
    R.Serie:=0; R.TemSerie:=False; R.Estado:=0;
    if (R.Modelo<>'2B') and (R.Modelo<>'2C') and (R.Modelo<>'2D') then
    raise Exception.Create('Modelo do cupom fiscal: 2B (máquina registradora), 2C (PDV) ou 2D (ECF).');
    if (R.Numero<1) or (R.Numero>999) then
    raise Exception.Create('Informe o número de ordem do ECF (1 a 999).');
    if (R.Coo<1) or (R.Coo>999999) then
    raise Exception.Create('Informe o COO do cupom fiscal (1 a 999999).');
  end else
  begin //NF e NFP.
    R.Chave:=''; R.Coo:=0;
    if (R.Estado<11) or (R.Estado>53) then
    raise Exception.Create('Informe a UF do emitente.');
    ConferirAnoMes(R.AnoMes);
    if not R.TemSerie then
    raise Exception.Create('Informe a série (0 a 999).');
    if R.Numero<1 then
    raise Exception.Create('Informe o número da nota.');
    if R.Tipo='NF' then
    begin
      R.Cpf:=''; R.Ie:='';
      if (R.Modelo<>'01') and (R.Modelo<>'02') then
      raise Exception.Create('Modelo da nota fiscal: 01 (modelo 1/1A) ou 02 (modelo 2).');
      if Length(R.Cnpj)<>14 then
      raise Exception.Create('Informe o CNPJ do emitente.');
    end else
    begin
      if (R.Modelo<>'01') and (R.Modelo<>'04') then
      raise Exception.Create('Modelo da nota do produtor: 01 (NF modelo 1/1A) ou 04 (NF de produtor).');
      if (R.Cnpj<>'') and (R.Cpf<>'') then
      raise Exception.Create('Informe o CNPJ ou o CPF do produtor, não os dois.');
      if (Length(R.Cnpj)<>14) and (Length(R.Cpf)<>11) then
      raise Exception.Create('Informe o CNPJ ou o CPF do produtor.');
      if R.Ie='' then
      raise Exception.Create('Informe a inscrição estadual do produtor (ou ISENTO).');
    end;
  end;

  //a mesma nota referenciada duas vezes.
  DM.TBNfeRef.First;
  while not DM.TBNfeRef.Eof do
  begin
    if (DM.TBNfeRefNFR_CODIGO.Value<>Codigo) and (DM.TBNfeRefNFR_TIPO.Value=R.Tipo) then
    begin
      if R.Chave<>'' then
      Repetida:=Digitos(DM.TBNfeRefNFR_CHAVEACESSO.Value)=R.Chave else
      Repetida:=(DM.TBNfeRefNFR_MODELO.Value=R.Modelo) and (DM.TBNfeRefNFR_NUMERO.Value=R.Numero) and
                (DM.TBNfeRefNFR_SERIE.Value=R.Serie) and (DM.TBNfeRefNFR_COO.Value=R.Coo) and
                (AlfaNumerico(DM.TBNfeRefNFR_CNPJEMITENTE.Value)=R.Cnpj) and (Digitos(DM.TBNfeRefNFR_CPFEMITENTE.Value)=R.Cpf);
      if Repetida then
      raise Exception.Create('Esta nota já está referenciada nesta NF-e.');
    end;
    DM.TBNfeRef.Next;
  end;
end;

procedure GravarReferenciada(DM: TDMFirenet; const R: TReferenciada);
//com a TBNfeRef em Insert ou Edit; vazio grava nulo.
  procedure Texto(F: TField; const Valor: String);
  begin
    if Valor='' then F.Clear else F.AsString:=Valor;
  end;
  procedure Inteiro(F: TField; Valor: Integer; Usa: Boolean);
  begin
    if Usa then F.AsInteger:=Valor else F.Clear;
  end;
var Documento: Boolean;
begin
  Documento:=(R.Tipo='NF') or (R.Tipo='NFP');
  DM.TBNfeRefNFR_TIPO.Value:=R.Tipo;
  Texto(DM.TBNfeRefNFR_CHAVEACESSO,R.Chave);
  Texto(DM.TBNfeRefNFR_ANOMES,R.AnoMes);
  if R.Cnpj<>'' then Texto(DM.TBNfeRefNFR_CNPJEMITENTE,FormatarCnpj(R.Cnpj)) else DM.TBNfeRefNFR_CNPJEMITENTE.Clear;
  if R.Cpf<>''  then Texto(DM.TBNfeRefNFR_CPFEMITENTE,FormatarCpf(R.Cpf))    else DM.TBNfeRefNFR_CPFEMITENTE.Clear;
  Texto(DM.TBNfeRefNFR_IEEMITENTE,R.Ie);
  Texto(DM.TBNfeRefNFR_MODELO,R.Modelo);
  Inteiro(DM.TBNfeRefNFR_NUMERO,R.Numero,R.Numero>0);
  Inteiro(DM.TBNfeRefNFR_SERIE,R.Serie,Documento);
  Inteiro(DM.TBNfeRefNFR_COO,R.Coo,R.Tipo='CF');
  Inteiro(DM.TBNfeRefNFR_ESTADOCODIGO,R.Estado,Documento);
end;

procedure Inserir(DM: TDMFirenet; Req: THorseRequest);
var R: TReferenciada;
begin
  R:=LerReferenciada(Req);
  DM.TBNfeRef.Close;
  DM.TBNfeRef.Open;
  if DM.TBNfeRef.RecordCount>=MaxReferenciadas then
  raise Exception.Create('A NF-e aceita até '+MaxReferenciadas.ToString+' notas referenciadas.');
  ConferirReferenciada(DM,R,0);

  FormMain.Logar(PrefixLog+'(inserir) NF-e '+DM.TBNfeNFE_CODIGO.AsString+', '+R.Tipo);
  DM.TBNfeRef.Insert;
  try
    DM.TBNfeRefNFR_NFE.Value:=DM.TBNfeNFE_CODIGO.Value; //AfterInsert da TBNfeRef do Firenet.
    GravarReferenciada(DM,R);
    DM.TBNfeRef.Post;
  except
    DM.TBNfeRef.Cancel;
    raise;
  end;
end;

procedure Atualizar(DM: TDMFirenet; Req: THorseRequest);
var
  R: TReferenciada;
  NFR_CODIGO: Integer;
begin
  NFR_CODIGO:=SoNumeros(Campo(Req,'NFR_CODIGO'));
  R:=LerReferenciada(Req);
  DM.TBNfeRef.Close;
  DM.TBNfeRef.Open;
  ConferirReferenciada(DM,R,NFR_CODIGO);
  if not DM.TBNfeRef.Locate('NFR_CODIGO',NFR_CODIGO,[]) then
  raise Exception.Create('Nota referenciada não encontrada nesta NF-e.');

  FormMain.Logar(PrefixLog+'(atualizar) '+NFR_CODIGO.ToString+', NF-e '+DM.TBNfeNFE_CODIGO.AsString);
  DM.TBNfeRef.Edit;
  try
    GravarReferenciada(DM,R);
    DM.TBNfeRef.Post;
  except
    DM.TBNfeRef.Cancel;
    raise;
  end;
end;

procedure Excluir(DM: TDMFirenet; Req: THorseRequest);
var NFR_CODIGO: Integer;
begin
  NFR_CODIGO:=SoNumeros(Campo(Req,'NFR_CODIGO'));
  DM.TBNfeRef.Close;
  DM.TBNfeRef.Open;
  if not DM.TBNfeRef.Locate('NFR_CODIGO',NFR_CODIGO,[]) then
  raise Exception.Create('Nota referenciada não encontrada nesta NF-e.');
  FormMain.Logar(PrefixLog+'(excluir) '+NFR_CODIGO.ToString+', NF-e '+DM.TBNfeNFE_CODIGO.AsString);
  DM.TBNfeRef.Delete;
end;

procedure ExcluirTodas(DM: TDMFirenet);
begin
  DM.TBNfeRef.Close;
  DM.TBNfeRef.Open;
  if DM.TBNfeRef.IsEmpty then
  raise Exception.Create('Não existe nenhuma nota para excluir.');
  FormMain.Logar(PrefixLog+'(excluirtodas) NF-e '+DM.TBNfeNFE_CODIGO.AsString);
  DM.TBNfeRef.First;
  while not DM.TBNfeRef.IsEmpty do
  DM.TBNfeRef.Delete;
end;

function Localizar(DM: TDMFirenet; Req: THorseRequest; NfeAtual: Integer): TJSONObject;
//op referenciadalocalizar: ORIGEM (NFE, COMPRA ou CTE) e PESQUISA (numero, parte do nome ou da chave). Ate 50, mais recentes primeiro.
var
  Origem, Pesquisa, Filtro: String;
  Numero: Integer;
begin
  Origem:=UpperCase(Campo(Req,'ORIGEM'));
  Pesquisa:=UpperCase(Campo(Req,'PESQUISA'));
  Numero:=-1;
  if (Pesquisa<>'') and (Digitos(Pesquisa)=Pesquisa) and (Length(Pesquisa)<=9) then
  Numero:=StrToInt(Pesquisa);

  if Origem='NFE' then
  begin
    if Pesquisa<>'' then Filtro:=' and (NFE_CODIGO=:numero or NFE_NOME containing :texto or NFE_CHAVEACESSO containing :texto)' else Filtro:='';
    DM.Query1.SQL.Text:='select first 50 NFE_CODIGO as CODIGO, NFE_CODIGO as NUMERO, NFE_DTEMISSAO as DATA, NFE_NOME as NOME, '+
      'NFE_VALORTOTAL as VALOR, NFE_CHAVEACESSO as CHAVE from NFE '+
      'where char_length(trim(coalesce(NFE_CHAVEACESSO,'''')))=44 and coalesce(NFE_PROTOCOLO,'''')<>'''' and NFE_CODIGO<>:atual'+Filtro+
      ' order by NFE_CODIGO desc';
  end else
  if Origem='COMPRA' then
  begin
    if Pesquisa<>'' then Filtro:=' and (COM_CODIGO=:numero or COM_NOTANUMERO=:numero or COM_NOME containing :texto or COM_CHAVEACESSO containing :texto)' else Filtro:='';
    DM.Query1.SQL.Text:='select first 50 COM_CODIGO as CODIGO, COM_NOTANUMERO as NUMERO, COM_NOTADATA as DATA, COM_NOME as NOME, '+
      'COM_VALORTOTAL as VALOR, COM_CHAVEACESSO as CHAVE from COMPRAS '+
      'where char_length(trim(coalesce(COM_CHAVEACESSO,'''')))=44'+Filtro+
      ' order by COM_CODIGO desc';
  end else
  if Origem='CTE' then
  begin
    if Pesquisa<>'' then Filtro:=' and (CTE_CODIGO=:numero or CTE_TOMADORNOME containing :texto or CTE_CHAVEACESSO containing :texto)' else Filtro:='';
    DM.Query1.SQL.Text:='select first 50 CTE_CODIGO as CODIGO, CTE_CODIGO as NUMERO, CTE_DTEMISSAO as DATA, CTE_TOMADORNOME as NOME, '+
      'CTE_VALORTOTAL as VALOR, CTE_CHAVEACESSO as CHAVE from CTE '+
      'where char_length(trim(coalesce(CTE_CHAVEACESSO,'''')))=44'+Filtro+
      ' order by CTE_CODIGO desc';
  end else
  raise Exception.Create('Origem inválida.');

  DM.Query1.Close;
  if Origem='NFE' then DM.Query1.ParamByName('atual').AsInteger:=NfeAtual;
  if Pesquisa<>'' then
  begin
    DM.Query1.ParamByName('numero').AsInteger:=Numero;
    DM.Query1.ParamByName('texto').AsString:=Pesquisa;
  end;
  DM.Query1.Open;
  Result:=TJSONObject.Create;
  Result.AddPair('erro','N');
  Result.AddPair('msg',DM.Query1.ToJSONArray);
  DM.Query1.Close;
end;

function Referenciadas(DM: TDMFirenet; Req: THorseRequest; const Operacao: String): TJSONObject;
var NFE_CODIGO: Integer;
begin
  try
    NFE_CODIGO:=SoNumeros(Campo(Req,'NFE_CODIGO'));
    if Operacao='referenciadalocalizar' then
    Exit(Localizar(DM,Req,NFE_CODIGO));

    AbrirNfe(DM,NFE_CODIGO);
    if Operacao<>'referenciadas' then
    ConferirNfeAberta(DM); //Firenet.Nfes

    if Operacao='referenciadainserir'      then Inserir(DM,Req) else
    if Operacao='referenciadaatualizar'    then Atualizar(DM,Req) else
    if Operacao='referenciadaexcluir'      then Excluir(DM,Req) else
    if Operacao='referenciadaexcluirtodas' then ExcluirTodas(DM) else
    if Operacao<>'referenciadas' then
    raise Exception.Create('Recurso não encontrado.');

    Result:=Lista(DM);
    DM.TBNfe.Close;
  except on ex:Exception do
    begin
      FormMain.Logar(PrefixLog+'('+Operacao+') exception: '+ex.Message);
      Result:=RetornoErro(ex.Message);
    end;
  end;
end;

end.
