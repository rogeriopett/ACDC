//Atualizacoes:
//2026.11.23 - Opcoes da reforma tributaria: selectGovernamental, selectGovernamentalOp, selectNotaCredito e selectNotaDebito.
//2026.11.29 - selectEstados (codigo IBGE) e selectMeses, para os relatorios de clientes.
//2026.12.01 - selectPeriodoMensalidade (Mensalidades).
//2026.12.01 - Opcoes do boleto (itens dos DBComboBox do FormBoletos): selectAceite, selectMoraTipo, selectMultaTipo, selectProtestoTipo, selectDescontoBoleto e selectStatusBoletos.
//2026.12.03 - Opcoes da NF-e (itens dos DBComboBox do FormNfe): selectFinalidadeNfe, selectTipoEmissaoNfe e selectIntermediador.
//2026.12.04 - selectFrete: opcoes 3 - REMETENTE (PROPRIO) e 4 - DESTINATARIO (PROPRIO), como no Firenet.
//2026.12.10 - selectMeioPagamento igual ao DBComboBox8 do FormCondicoes (05, 17 e 19 com o texto do Firenet; 20, 21 e 22 novos); selectTipoIntegracao e selectTipoPagamento.
//2026.12.11 - Opcoes da NFS-e (itens dos DBComboBox do FormNfse): selectCstIss, selectRetencaoIss, selectRetencaoRespIss, selectFinalidadeNfse e selectGovernamentalOpNfse.
//2026.12.15 - Opcoes dos parametros da empresa (itens dos DBComboBox do FormParametros): selectAmbientes, selectHoras, selectFusos, selectVersaoNfe,
//             selectVersaoCte, selectVersaoMdfe, selectValorPorcentagem, selectBoletoPadrao, selectGnreReceita, selectTipoDanfce, selectLibSsl,
//             selectLibCrypt, selectLibHttp, selectLibXmlSign, selectProvedorNfse, selectVersaoNfse, selectServicosPrint, selectComissaoPor,
//             selectTabelaPreco, selectCodigoExpresso e selectVenderComposto.
//2026.12.15 - Opcoes das turmas (FormTurmas/FormTurmasData/FormTurmasAlunos): selectStatusTurma, selectTipoCalendario e selectStatusMatricula.
//2026.12.16 - Opcoes das matriculas (FormMatriculas): selectStatusMatricula com todos os status (C cancelada e T transferida),
//             selectSimNaoIndefinido (aprovado e tipo de pagamento), selectTipoAluno e selectTipoMatricula.
//2026.12.16 - Opcoes das frotas (FormFrotas): selectTipoPropriedade, selectTipoVeiculo, selectTipoRodado, selectTipoCarroceria e selectTipoProprietario.
//2026.12.16 - Opcoes do CT-e (FormConhecimentos, FormConhecimentosNotas e FormConhecimentosCarga): selectTipoEmissaoCte, selectFinalidadeCte,
//             selectTipoServicoCte, selectModalCte, selectFormaPagtoServico, selectPagoPor, selectEntregaData, selectEntregaHora, selectSeguroCte,
//             selectTomadorCte, selectLotacao, selectAereoTarifaClasse, selectTipoNotaCte, selectTipoOutrosCte e selectUnidadeMedidaCte.
//2026.12.18 - Opcoes dos seguros (FormSeguros e FormSegurosParcelas): selectStatusSeguro, selectOrigemSeguro e selectDiaPreferencial.
//2026.12.18 - Opcoes das ordens de servico (FormServicos): selectStatusServico, selectAndamentoServico, selectDataServico,
//             selectStatusServicoRel e selectStatusChecklist.
//2026.12.18 - selectStatusChecklist com a descricao das letras (N nenhum, O ok, A alerta, D defeito) e a cor do badge.
export const selectSimNao = [
    { value: "S", label: "SIM" },
    { value: "N", label: "NÃO" }
];

export const selectAtivoInativo = [
    { value: "A", label: "ATIVO" },
    { value: "I", label: "INATIVO" }
];

// opcoes do boleto: os valores sao os gravados pelo Firenet (DBComboBox do FormBoletos).
export const selectAceite = [
    { value: "A", label: "A - ACEITE" },
    { value: "N", label: "N - NÃO ACEITE" },
];

export const selectMoraTipo = [
    { value: "ISENTO", label: "ISENTO" },
    { value: "TAXA DIARIA", label: "TAXA DIÁRIA" },
    { value: "TAXA MENSAL", label: "TAXA MENSAL" },
    { value: "VALOR DIA", label: "VALOR DIA" },
    { value: "VALOR MENSAL", label: "VALOR MENSAL" },
];

export const selectMultaTipo = [
    { value: "ISENTO", label: "ISENTO" },
    { value: "PERCENTUAL", label: "PERCENTUAL" },
    { value: "VALOR FIXO", label: "VALOR FIXO" },
];

export const selectProtestoTipo = [
    { value: "CANCELAMENTO", label: "CANCELAMENTO" },
    { value: "NAO NEGATIVAR", label: "NÃO NEGATIVAR" },
    { value: "NAO PROTESTAR", label: "NÃO PROTESTAR" },
    { value: "NEGATIVAR CORRIDO", label: "NEGATIVAR CORRIDO" },
    { value: "NEGATIVAR UTEIS", label: "NEGATIVAR ÚTEIS" },
    { value: "NENHUM", label: "NENHUM" },
    { value: "PROTESTAR CORRIDO", label: "PROTESTAR CORRIDO" },
    { value: "PROTESTAR UTEIS", label: "PROTESTAR ÚTEIS" },
];

export const selectDescontoBoleto = [
    { value: "0 - SEM DESCONTO", label: "0 - SEM DESCONTO" },
    { value: "1 - VALOR FIXO ATE A DATA INFORMADA", label: "1 - VALOR FIXO ATÉ A DATA INFORMADA" },
    { value: "2 - PERCENTUAL ATE A DATA INFORMADA", label: "2 - PERCENTUAL ATÉ A DATA INFORMADA" },
];

export const selectStatusBoletos = [
    { value: "A", label: "ABERTO" },
    { value: "B", label: "BAIXADO" },
    { value: "C", label: "CANCELADO" },
];

export const selectAliquotaPor = [
    { value: "E", label: "ESTADO" },
    { value: "P", label: "PRODUTO" }
];

export const selectDiaVencimento = [
    { value: "0", label: "0" },
    { value: "1", label: "1" },
    { value: "2", label: "2" },
    { value: "3", label: "3" },
    { value: "4", label: "4" },
    { value: "5", label: "5" },
    { value: "6", label: "6" },
    { value: "7", label: "7" },
    { value: "8", label: "8" },
    { value: "9", label: "9" },
    { value: "10", label: "10" },
    { value: "11", label: "11" },
    { value: "12", label: "12" },
    { value: "13", label: "13" },
    { value: "14", label: "14" },
    { value: "15", label: "15" },
    { value: "16", label: "16" },
    { value: "17", label: "17" },
    { value: "18", label: "18" },
    { value: "19", label: "19" },
    { value: "20", label: "20" },
    { value: "21", label: "21" },
    { value: "22", label: "22" },
    { value: "23", label: "23" },
    { value: "24", label: "24" },
    { value: "25", label: "25" },
    { value: "26", label: "26" },
    { value: "27", label: "27" },
    { value: "28", label: "28" },
]

export const selectDesoneracao = [
    { value: "00 - NENHUM", label: "00 - NENHUM" },
    { value: "01 - TAXI", label: "01 - TAXI" },
    { value: "02 - DEFICIENTE FISICO", label: "02 - DEFICIENTE FISICO" },
    { value: "03 - PRODUTOR AGROPECUARIO", label: "03 - PRODUTOR AGROPECUARIO" },
    { value: "04 - FROTISTA/LOCADORA", label: "04 - FROTISTA/LOCADORA" },
    { value: "05 - DIPLOMATICO/CONSULAR", label: "05 - DIPLOMATICO/CONSULAR" },
    { value: "06 - UTILITARIOS E MOTOCICLETAS DA AMAZONIA OCIDENTAL E AREAS DE LIVRE COMERCIO", label: "06 - UTILITARIOS E MOTOCICLETAS DA AMAZONIA OCIDENTAL E AREAS DE LIVRE COMERCIO" },
    { value: "07 - SUFRAMA", label: "07 - SUFRAMA" },
    { value: "08 - VENDA A ORGAOS PUBLICOS", label: "08 - VENDA A ORGAOS PUBLICOS" },
    { value: "09 - OUTROS", label: "09 - OUTROS" },
    { value: "10 - DEFICIENTE CONDUTOR", label: "10 - DEFICIENTE CONDUTOR" },
    { value: "11 - DEFICIENTE NAO CONDUTOR", label: "11 - DEFICIENTE NAO CONDUTOR" },
    { value: "12 - ORGAO DE FOMENTO E DESENVOLVIMENTO AGROPECUARIO", label: "12 - ORGAO DE FOMENTO E DESENVOLVIMENTO AGROPECUARIO" },
    { value: "16 - OLIMPIADAS RIO 2016", label: "16 - OLIMPIADAS RIO 2016" },
    { value: "90 - SOLICITACAO DO FISCO", label: "90 - SOLICITACAO DO FISCO" },
];

export const selectEntradaSaida = [
    { value: "E", label: "ENTRADA" },
    { value: "S", label: "SAIDA" }, 
];

export const selectEnquadramento = [
    { value: "SIMPLES NACIONAL", label: "SIMPLES NACIONAL" },
    { value: "LUCRO PRESUMIDO", label: "LUCRO PRESUMIDO" },
    { value: "LUCRO REAL", label: "LUCRO REAL" },
];

export const selectEnquadramentoNum = [
    { value: "1 - SIMPLES NACIONAL", label: "1 - SIMPLES NACIONAL" },
    { value: "2 - LUCRO PRESUMIDO", label: "2 - LUCRO PRESUMIDO" },
    { value: "3 - LUCRO REAL", label: "3 - LUCRO REAL" },
];

export const selectEnquadramentoIss = [
    { value: "1 - MICROEMPRESA MUNICIPAL", label: "1 - MICROEMPRESA MUNICIPAL" },
    { value: "2 - ESTIMATIVA", label: "2 - ESTIMATIVA" },
    { value: "3 - SOCIEDADE DE PROFISSIONAIS", label: "3 - SOCIEDADE DE PROFISSIONAIS" },
    { value: "4 - COOPERATIVA", label: "4 - COOPERATIVA" },
    { value: "5 - MICROEMPRESARIO INDIVIDUAL", label: "5 - MICROEMPRESARIO INDIVIDUAL" },
    { value: "6 - MICROEMPRESARIO E EMPRESA DE PEQUENO PORTE", label: "6 - MICROEMPRESARIO E EMPRESA DE PEQUENO PORTE" },
];

export const selectEspecieDoc = [
    { value: '01 - CH - CHEQUE', label: '01 - CH - CHEQUE' },
    { value: '02 - DM - DUPLICATA MERCANTIL', label: '02 - DM - DUPLICATA MERCANTIL' },
    { value: '03 - DMI - DUPLICATA MERCANTIL P/ INDICACAO', label: '03 - DMI - DUPLICATA MERCANTIL P/ INDICACAO' },
    { value: '04 - DS - DUPLICATA DE SERVICO', label: '04 - DS - DUPLICATA DE SERVICO' },
    { value: '05 - DSI - DUPLICATA DE SERVICO P/ INDICACAO', label: '05 - DSI - DUPLICATA DE SERVICO P/ INDICACAO' },
    { value: '06 - DR - DUPLICATA RURAL', label: '06 - DR - DUPLICATA RURAL' },
    { value: '07 - LC - LETRA DE CAMBIO', label: '07 - LC - LETRA DE CAMBIO' },
    { value: '08 - NCC - NOTA DE CREDITO COMERCIAL', label: '08 - NCC - NOTA DE CREDITO COMERCIAL' },
    { value: '09 - NCE - NOTA DE CREDITO A EXPORTACAO', label: '09 - NCE - NOTA DE CREDITO A EXPORTACAO' },
    { value: '10 - NCI - NOTA DE CREDITO INDUSTRIAL', label: '10 - NCI - NOTA DE CREDITO INDUSTRIAL' },
    { value: '11 - NCR - NOTA DE CREDITO RURAL', label: '11 - NCR - NOTA DE CREDITO RURAL' },
    { value: '12 - NP - NOTA PROMISSORIA', label: '12 - NP - NOTA PROMISSORIA' },
    { value: '13 - NPR - NOTA PROMISSORIA RURAL', label: '13 - NPR - NOTA PROMISSORIA RURAL' },
    { value: '14 - TM - TRIPLICATA MERCANTIL', label: '14 - TM - TRIPLICATA MERCANTIL' },
    { value: '15 - TS - TRIPLICATA DE SERVICO', label: '15 - TS - TRIPLICATA DE SERVICO' },
    { value: '16 - NS - NOTA DE SEGURO', label: '16 - NS - NOTA DE SEGURO' },
    { value: '17 - RC - RECIBO', label: '17 - RC - RECIBO' },
    { value: '18 - FAT - FATURA', label: '18 - FAT - FATURA' },
    { value: '19 - ND - NOTA DE DEBITO', label: '19 - ND - NOTA DE DEBITO' },
    { value: '20 - AP - APOLICE DE SEGURO', label: '20 - AP - APOLICE DE SEGURO' },
    { value: '21 - ME - MENSALIDADE ESCOLAR', label: '21 - ME - MENSALIDADE ESCOLAR' },
    { value: '22 - PC - PARCELA DE CONSORCIO', label: '22 - PC - PARCELA DE CONSORCIO' },
    { value: '23 - NF - NOTA FISCAL', label: '23 - NF - NOTA FISCAL' },
    { value: '24 - DD - DOCUMENTO DE DIVIDA', label: '24 - DD - DOCUMENTO DE DIVIDA' },
    { value: '25 - XX - CEDULA DE PRODUTO RURAL', label: '25 - XX - CEDULA DE PRODUTO RURAL' },
    { value: '26 - XX - WARRANT', label: '26 - XX - WARRANT' },
    { value: '27 - XX - DIVIDA ATIVA DE ESTADO', label: '27 - XX - DIVIDA ATIVA DE ESTADO' },
    { value: '28 - XX - DIVIDA ATIVA DE MUNICIPIO', label: '28 - XX - DIVIDA ATIVA DE MUNICIPIO' },
    { value: '29 - XX - DIVIDA ATIVA DA UNIAO', label: '29 - XX - DIVIDA ATIVA DA UNIAO' },
    { value: '30 - XX - ENCARGOS CONDOMINIAIS', label: '30 - XX - ENCARGOS CONDOMINIAIS' },
    { value: '31 - CC - CARTAO DE CREDITO', label: '31 - CC - CARTAO DE CREDITO' },
    { value: '99 - XX - OUTROS', label: '99 - XX - OUTROS' }
];

// value = codigo IBGE do estado (ESD_CODIGO / CLI_ESTADOCODIGO).
export const selectEstados = [
    { value: "", label: "TODOS" },
    { value: "12", label: "AC - ACRE" },
    { value: "27", label: "AL - ALAGOAS" },
    { value: "16", label: "AP - AMAPÁ" },
    { value: "13", label: "AM - AMAZONAS" },
    { value: "29", label: "BA - BAHIA" },
    { value: "23", label: "CE - CEARÁ" },
    { value: "53", label: "DF - DISTRITO FEDERAL" },
    { value: "32", label: "ES - ESPÍRITO SANTO" },
    { value: "52", label: "GO - GOIÁS" },
    { value: "21", label: "MA - MARANHÃO" },
    { value: "51", label: "MT - MATO GROSSO" },
    { value: "50", label: "MS - MATO GROSSO DO SUL" },
    { value: "31", label: "MG - MINAS GERAIS" },
    { value: "15", label: "PA - PARÁ" },
    { value: "25", label: "PB - PARAÍBA" },
    { value: "41", label: "PR - PARANÁ" },
    { value: "26", label: "PE - PERNAMBUCO" },
    { value: "22", label: "PI - PIAUÍ" },
    { value: "33", label: "RJ - RIO DE JANEIRO" },
    { value: "24", label: "RN - RIO GRANDE DO NORTE" },
    { value: "43", label: "RS - RIO GRANDE DO SUL" },
    { value: "11", label: "RO - RONDÔNIA" },
    { value: "14", label: "RR - RORAIMA" },
    { value: "42", label: "SC - SANTA CATARINA" },
    { value: "35", label: "SP - SÃO PAULO" },
    { value: "28", label: "SE - SERGIPE" },
    { value: "17", label: "TO - TOCANTINS" },
];

export const selectEstadoCivil = [
    { value: "CASADO", label: "CASADO" },
    { value: "DIVORCIADO", label: "DIVORCIADO" },
    { value: "SEPARADO", label: "SEPARADO" },
    { value: "SOLTEIRO", label: "SOLTEIRO" },
    { value: "NAO TEM", label: "NAO TEM" },
];

export const selectFrete = [
    { value: "0 - EMITENTE", label: "0 - EMITENTE" },
    { value: "1 - DEST/REM", label: "1 - DEST/REM" },
    { value: "2 - TERCEIROS", label: "2 - TERCEIROS" },
    { value: "3 - REMETENTE (PROPRIO)", label: "3 - REMETENTE (PROPRIO)" },
    { value: "4 - DESTINATARIO (PROPRIO)", label: "4 - DESTINATARIO (PROPRIO)" },
    { value: "9 - SEM FRETE", label: "9 - SEM FRETE" },
];

export const selectFormaPagamento = [
    { value: "BOLETO", label: "BOLETO" },
    { value: "FATURA", label: "FATURA" },
    { value: "DINHEIRO", label: "DINHEIRO" },
    { value: "CHEQUE", label: "CHEQUE" },
    { value: "CHEQUE-PRE", label: "CHEQUE-PRE" },
    { value: "CARTAO CREDITO", label: "CARTAO CREDITO" },
    { value: "CARTAO DEBITO", label: "CARTAO DEBITO" },
    { value: "DEPOSITO", label: "DEPOSITO" },
    { value: "PIX", label: "PIX" },
    { value: "PONTOS", label: "PONTOS" },
    { value: "PROMISSORIA", label: "PROMISSORIA" },
];

// Reforma tributária: tipo de ente governamental (mesmas opções do Firenet).
export const selectGovernamental = [
    { value: "0 - NENHUM", label: "0 - NENHUM" },
    { value: "1 - UNIAO", label: "1 - UNIAO" },
    { value: "2 - ESTADO", label: "2 - ESTADO" },
    { value: "3 - DISTRITO FEDERAL", label: "3 - DISTRITO FEDERAL" },
    { value: "4 - MUNICIPIO", label: "4 - MUNICIPIO" },
];

// Reforma tributária: tipo de operação com ente governamental (mesmas opções do Firenet).
export const selectGovernamentalOp = [
    { value: "0 - NENHUM", label: "0 - NENHUM" },
    { value: "1 - FORNECIMENTO", label: "1 - FORNECIMENTO" },
    { value: "2 - RECEBIMENTO DE PAGAMENTO", label: "2 - RECEBIMENTO DE PAGAMENTO" },
];

export const selectIndicadorIss = [
    { value: "1 - EXIGIVEL", label: "1 - EXIGIVEL" },
    { value: "2 - NAO INCIDENCIA", label: "2 - NAO INCIDENCIA" },
    { value: "3 - ISENCAO", label: "3 - ISENCAO" },
    { value: "4 - EXPORTACAO", label: "4 - EXPORTACAO" },
    { value: "5 - IMUNIDADE", label: "5 - IMUNIDADE" },
    { value: "6 - EXIGIBILIDADE SUSPENSA POR DECISAO JUDICIAL", label: "6 - EXIGIBILIDADE SUSPENSA POR DECISAO JUDICIAL" },
    { value: "7 - EXIGIBILIDADE SUSPENSA POR PROCESSO ADM.", label: "7 - EXIGIBILIDADE SUSPENSA POR PROCESSO ADM." },
];

export const selectIntermedio = [
    { value: "1 - IMPORTACAO POR CONTA PROPRIA", label: "1 - IMPORTACAO POR CONTA PROPRIA" },
    { value: "2 - IMPORTACAO POR CONTA A ORDEM", label: "2 - IMPORTACAO POR CONTA A ORDEM" },
    { value: "3 - IMPORTACAO POR ENCOMENDA", label: "3 - IMPORTACAO POR ENCOMENDA" },
];

export const selectOrigem = [
    { value: "0 - NACIONAL", label: "0 - NACIONAL" },
    { value: "1 - ESTRANGEIRA - IMPORTACAO DIRETA", label: "1 - ESTRANGEIRA - IMPORTACAO DIRETA" },
    { value: "2 - ESTRANGEIRA - ADQUIRIDA NO MERCADO INTERNO", label: "2 - ESTRANGEIRA - ADQUIRIDA NO MERCADO INTERNO" },
    { value: "3 - NACIONAL - MERCADORIA OU BEM COM CONTEUDO DE IMPORTACAO SUPERIOR A 40% E INFERIOR OU IGUAL A 70%", label: "3 - NACIONAL - MERCADORIA OU BEM COM CONTEUDO DE IMPORTACAO SUPERIOR A 40% E INFERIOR OU IGUAL A 70%" },
    { value: "4 - NACIONAL - EM CONFORMIDADE COM PROCESSOS PRODUTIVOS BASICOS", label: "4 - NACIONAL - EM CONFORMIDADE COM PROCESSOS PRODUTIVOS BASICOS" },
    { value: "5 - NACIONAL - MERCADORIA OU BEM COM CONTEUDO DE IMPORTACAO INFERIOR OU IGUAL A 40%", label: "5 - NACIONAL - MERCADORIA OU BEM COM CONTEUDO DE IMPORTACAO INFERIOR OU IGUAL A 40%" },
    { value: "6 - ESTRANGEIRA - IMPORTACAO DIRETA SEM SIMILAR NACIONAL CONSTANTE EM LISTA DA CAMEX E GAS NATURAL", label: "6 - ESTRANGEIRA - IMPORTACAO DIRETA SEM SIMILAR NACIONAL CONSTANTE EM LISTA DA CAMEX E GAS NATURAL" },
    { value: "7 - ESTRANGEIRA - ADQUIRIDA NO MERCADO INTERNO SEM SIMILAR NACIONAL CONSTANTE EM LISTA DA CAMEX E GAS NATURAL", label: "7 - ESTRANGEIRA - ADQUIRIDA NO MERCADO INTERNO SEM SIMILAR NACIONAL CONSTANTE EM LISTA DA CAMEX E GAS NATURAL" },
    { value: "8 - NACIONAL - MERCADORIA OU BEM COM CONTEUDO DE IMPORTACAO SUPERIOR A 70%", label: "8 - NACIONAL - MERCADORIA OU BEM COM CONTEUDO DE IMPORTACAO SUPERIOR A 70%" },
];

export const selectLayoutCnab = [
    { value: "CNAB 240", label: "CNAB 240" },
    { value: "CNAB 400", label: "CNAB 400" },
];

export const selectMeioPagamento = [
    { value: "01 - DINHEIRO", label: "01 - DINHEIRO" },
    { value: "02 - CHEQUE", label: "02 - CHEQUE" },
    { value: "03 - CARTAO DE CREDITO", label: "03 - CARTAO DE CREDITO" },
    { value: "04 - CARTAO DE DEBITO", label: "04 - CARTAO DE DEBITO" },
    { value: "05 - CARTAO DA LOJA", label: "05 - CARTAO DA LOJA" },
    { value: "10 - VALE ALIMENTACAO", label: "10 - VALE ALIMENTACAO" },
    { value: "11 - VALE REFEICAO", label: "11 - VALE REFEICAO" },
    { value: "12 - VALE PRESENTE", label: "12 - VALE PRESENTE" },
    { value: "13 - VALE COMBUSTIVEL", label: "13 - VALE COMBUSTIVEL" },
    { value: "15 - BOLETO BANCARIO", label: "15 - BOLETO BANCARIO" },
    { value: "16 - DEPOSITO BANCARIO", label: "16 - DEPOSITO BANCARIO" },
    { value: "17 - PAGAMENTO INSTANTANEO (PIX) DINAMICO", label: "17 - PAGAMENTO INSTANTANEO (PIX) DINAMICO" },
    { value: "18 - TRANSFERENCIA BANCARIA, CARTEIRA DIGITAL", label: "18 - TRANSFERENCIA BANCARIA, CARTEIRA DIGITAL" },
    { value: "19 - PROG FIDELIDADE, CASHBACK, CREDITO VIRTUAL", label: "19 - PROG FIDELIDADE, CASHBACK, CREDITO VIRTUAL" },
    { value: "20 - PAGAMENTO INSTANTANEO (PIX) ESTATICO", label: "20 - PAGAMENTO INSTANTANEO (PIX) ESTATICO" },
    { value: "21 - CREDITO EM LOJA", label: "21 - CREDITO EM LOJA" },
    { value: "22 - PAGAMENTO ELETRONICO NAO INFORMADO", label: "22 - PAGAMENTO ELETRONICO NAO INFORMADO" },
    { value: "90 - SEM PAGAMENTO", label: "90 - SEM PAGAMENTO" },
    { value: "99 - OUTROS", label: "99 - OUTROS" },
];

export const selectMeses = [
    { value: "1", label: "JANEIRO" },
    { value: "2", label: "FEVEREIRO" },
    { value: "3", label: "MARÇO" },
    { value: "4", label: "ABRIL" },
    { value: "5", label: "MAIO" },
    { value: "6", label: "JUNHO" },
    { value: "7", label: "JULHO" },
    { value: "8", label: "AGOSTO" },
    { value: "9", label: "SETEMBRO" },
    { value: "10", label: "OUTUBRO" },
    { value: "11", label: "NOVEMBRO" },
    { value: "12", label: "DEZEMBRO" },
];

// MNS_PERIODO: os valores sao os do Firenet (MARCO sem cedilha).
export const selectPeriodoMensalidade = [
    { value: "MENSAL", label: "MENSAL" },
    { value: "JANEIRO", label: "JANEIRO" },
    { value: "FEVEREIRO", label: "FEVEREIRO" },
    { value: "MARCO", label: "MARÇO" },
    { value: "ABRIL", label: "ABRIL" },
    { value: "MAIO", label: "MAIO" },
    { value: "JUNHO", label: "JUNHO" },
    { value: "JULHO", label: "JULHO" },
    { value: "AGOSTO", label: "AGOSTO" },
    { value: "SETEMBRO", label: "SETEMBRO" },
    { value: "OUTUBRO", label: "OUTUBRO" },
    { value: "NOVEMBRO", label: "NOVEMBRO" },
    { value: "DEZEMBRO", label: "DEZEMBRO" },
];
export const selectModalidade = [
    { value: "0 - MARGEM VALOR AGREGADO (%)", label: "0 - MARGEM VALOR AGREGADO (%)" },
    { value: "1 - PAUTA (VALOR)", label: "1 - PAUTA (VALOR)" },
    { value: "2 - PRECO TABELADO MAXIMO (VALOR)", label: "2 - PRECO TABELADO MAXIMO (VALOR)" },
    { value: "3 - VALOR DA OPERACAO", label: "3 - VALOR DA OPERACAO" },
];

// Reforma tributária: tipo da nota de crédito (mesmas opções do Firenet).
export const selectNotaCredito = [
    { value: "00 - NENHUM", label: "00 - NENHUM" },
];

// Reforma tributária: tipo da nota de débito (mesmas opções do Firenet).
export const selectNotaDebito = [
    { value: "00 - NENHUM", label: "00 - NENHUM" },
    { value: "01 - TRANSFERENCIA DE CREDITOS PARA COOPERATIVAS", label: "01 - TRANSFERENCIA DE CREDITOS PARA COOPERATIVAS" },
    { value: "02 - ANULACAO DE CREDITO POR SAIDAS IMUNES/ISENTAS", label: "02 - ANULACAO DE CREDITO POR SAIDAS IMUNES/ISENTAS" },
    { value: "03 - DEBITOS DE NOTAS FISCAIS NAO PROCESSADAS NA APURACAO", label: "03 - DEBITOS DE NOTAS FISCAIS NAO PROCESSADAS NA APURACAO" },
    { value: "04 - MULTA E JUROS", label: "04 - MULTA E JUROS" },
    { value: "05 - TRANSFERENCIA DE CREDITO NA SUCESSAO", label: "05 - TRANSFERENCIA DE CREDITO NA SUCESSAO" },
    { value: "06 - PAGAMENTO ANTECIPADO", label: "06 - PAGAMENTO ANTECIPADO" },
    { value: "07 - PERDA EM ESTOQUE", label: "07 - PERDA EM ESTOQUE" },
    { value: "08 - DESENQUADRAMENTO DO SIMPLES NACIONAL", label: "08 - DESENQUADRAMENTO DO SIMPLES NACIONAL" },
];

export const selectModalidadeST = [
    { value: "0 - PRECO TABELADO OU MAXIMO SUGERIDO", label: "0 - PRECO TABELADO OU MAXIMO SUGERIDO" },
    { value: "1 - LISTA NEGATIVA (VALOR)", label: "1 - LISTA NEGATIVA (VALOR)" },
    { value: "2 - LISTA POSITIVA (VALOR)", label: "2 - LISTA POSITIVA (VALOR)" },
    { value: "3 - LISTA NEUTRA (VALOR)", label: "3 - LISTA NEUTRA (VALOR)" },
    { value: "4 - MARGEM VALOR AGREGADO (%)", label: "4 - MARGEM VALOR AGREGADO (%)" },
    { value: "5 - PAUTA (VALOR)", label: "5 - PAUTA (VALOR)" },
    { value: "6 - VALOR DA OPERACAO", label: "6 - VALOR DA OPERACAO" },
];

export const selectPessoa = [
    { value: "F", label: "FISICA" },
    { value: "J", label: "JURIDICA" }
];

export const selectProdutoServico = [
    { value: "P", label: "PRODUTO" },
    { value: "S", label: "SERVIÇO" }
];

export const selectPropriaTerceiros = [
    { value: "P", label: "PRÓPRIA" },
    { value: "T", label: "TERCEIROS" }
];

export const selectStatusEmpresas = [
    { value: "A", label: "ATIVA" }, 
    { value: "I", label: "INATIVA" },
    { value: "N", label: "NOVA" },
];

export const selectStatusVendas = [
    { value: "T", label: "TODOS" },
    { value: "A", label: "ABERTOS" }, 
    { value: "C", label: "CANCELADOS" },
    { value: "F", label: "FINALIZADOS" },
    { value: "I", label: "INUTILIZADOS" },
];

export const selectStatusUsuarios = [
    { value: "A", label: "ATIVO" }, 
    { value: "C", label: "CONFIRMAR" },
    { value: "I", label: "INATIVO" },
];

export const selectTarget = [
    {value: "_self", label: "Abrir na mesma janela" },
    {value: "_blank", label: "Abrir em nova janela" }
];  

export const selectTipoAtendimento = [
    { value: "0 - NAO SE APLICA", label: "0 - NAO SE APLICA" },
    { value: "1 - OPERACAO PRESENCIAL", label: "1 - OPERACAO PRESENCIAL" },
    { value: "2 - OPERACAO NAO PRESENCIAL, PELA INTERNET", label: "2 - OPERACAO NAO PRESENCIAL, PELA INTERNET" },
    { value: "3 - OPERACAO NAO PRESENCIAL, TELEATENDIMENTO", label: "3 - OPERACAO NAO PRESENCIAL, TELEATENDIMENTO" },
    { value: "4 - NFC-E EM OPERACAO COM ENTREGA EM DOMICILIO", label: "4 - NFC-E EM OPERACAO COM ENTREGA EM DOMICILIO" },
    { value: "5 - OPERACAO PRESENCIAL FORA DO ESTABELECIMENTO", label: "5 - OPERACAO PRESENCIAL FORA DO ESTABELECIMENTO" },
    { value: "9 - OPERACAO NAO PRESENCIAL, OUTROS", label: "9 - OPERACAO NAO PRESENCIAL, OUTROS" },
];

export const selectTipoChave = [
    { value: "NENHUMA", label: "NENHUMA" },
    { value: "ALEATORIA", label: "ALEATORIA" },
    { value: "CELULAR", label: "CELULAR" },
    { value: "CNPJ", label: "CNPJ" },
    { value: "CPF", label: "CPF" },
    { value: "EMAIL", label: "EMAIL" },
];

export const selectTipoCobranca = [
    { value: 'NENHUM', label: 'NENHUM' },
    { value: 'SICOB', label: 'SICOB' },
    { value: 'SIGCB', label: 'SIGCB' },
];

export const selectTipoConsumidor = [
    { value: "0 - NORMAL", label: "0 - NORMAL" },
    { value: "1 - CONSUMIDOR FINAL", label: "1 - CONSUMIDOR FINAL" },
];

export const selectTipoDocto = [
    { value: "APLICACAO", label: "APLICACAO" }, 
    { value: "BOLETO", label: "BOLETO" }, 
    { value: "CHEQUE", label: "CHEQUE" }, 
    { value: "CHEQUE-PRE", label: "CHEQUE-PRE" }, 
    { value: "CONTA", label: "CONTA" }, 
    { value: "CARTAO DEBITO", label: "CARTAO DEBITO" }, 
    { value: "CARTAO CREDITO", label: "CARTAO CREDITO" }, 
    { value: "CUPOM FISCAL", label: "CUPOM FISCAL" },
    { value: "DEPOSITO", label: "DEPOSITO" },
    { value: "DINHEIRO", label: "DINHEIRO" },
    { value: "DUPLICATA", label: "DUPLICATA" },
    { value: "FATURA", label: "FATURA" },
    { value: "JUROS", label: "JUROS" },
    { value: "MULTA", label: "MULTA" },
    { value: "PIX", label: "PIX" },
    { value: "PONTOS", label: "PONTOS" },
    { value: "PROMISSORIA", label: "PROMISSORIA" },
    { value: "PROMISSORIA", label: "PROMISSORIA" },
    { value: "RECIBO", label: "RECIBO" },
    { value: "RESGATE APLICACAO", label: "RESGATE APLICACAO" },
    { value: "RESGATE POUPANCA", label: "RESGATE POUPANCA" },
    { value: "SALARIO", label: "SALARIO" },
    { value: "TARIFA", label: "TARIFA" },
    { value: "TITULO", label: "TITULO" },
    { value: "TRANSFERENCIA", label: "TRANSFERENCIA" },
    { value: "VALE", label: "VALE" },
    { value: "OUTROS", label: "OUTROS" },
];

export const selectTipoItem = [
    { value: "00 - MERCADORIA PARA REVENDA", label: "00 - MERCADORIA PARA REVENDA" },
    { value: "01 - MATERIA-PRIMA", label: "01 - MATERIA-PRIMA" },
    { value: "02 - EMBALAGEM", label: "02 - EMBALAGEM" },
    { value: "03 - PRODUTO EM PROCESSO", label: "03 - PRODUTO EM PROCESSO" },
    { value: "04 - PRODUTO ACABADO", label: "04 - PRODUTO ACABADO" },
    { value: "05 - SUBPRODUTO", label: "05 - SUBPRODUTO" },
    { value: "06 - PRODUTO INTERMEDIARIO", label: "06 - PRODUTO INTERMEDIARIO" },
    { value: "07 - MATERIAL DE USO E CONSUMO", label: "07 - MATERIAL DE USO E CONSUMO" },
    { value: "08 - ATIVO IMOBILIZADO", label: "08 - ATIVO IMOBILIZADO" },
    { value: "09 - SERVICOS", label: "09 - SERVICOS" },
    { value: "10 - OUTROS INSUMOS", label: "10 - OUTROS INSUMOS" },
    { value: "99 - OUTROS", label: "99 - OUTROS" },
];

// condicoes de pagamento: CPG_TIPOINTEGRACAO e CPG_TIPOPAGAMENTO (DBComboBox9/10 do FormCondicoes).
export const selectTipoIntegracao = [
    { value: "0 - NAO INFORMAR", label: "0 - NAO INFORMAR" },
    { value: "1 - PAGAMENTO INTEGRADO", label: "1 - PAGAMENTO INTEGRADO" },
    { value: "2 - PAGAMENTO NAO INTEGRADO", label: "2 - PAGAMENTO NAO INTEGRADO" },
];

export const selectTipoPagamento = [
    { value: "0 - PAGAMENTO A VISTA", label: "0 - PAGAMENTO A VISTA" },
    { value: "1 - PAGAMENTO A PRAZO", label: "1 - PAGAMENTO A PRAZO" },
    { value: "2 - OUTROS", label: "2 - OUTROS" },
];

export const selectTipoOperacao = [
    { value: "1 - OPERACAO INTERNA", label: "1 - OPERACAO INTERNA" },
    { value: "2 - OPERACAO INTERESTADUAL", label: "2 - OPERACAO INTERESTADUAL" },
    { value: "3 - OPERACAO COM EXTERIOR", label: "3 - OPERACAO COM EXTERIOR" },
];

export const selectViaTransporte = [
    { value: "01 - MARITIMA", label: "01 - MARITIMA" },
    { value: "02 - FLUVIAL", label: "02 - FLUVIAL" },
    { value: "03 - LACUSTRE", label: "03 - LACUSTRE" },
    { value: "04 - AEREA", label: "04 - AEREA" },
    { value: "05 - POSTAL", label: "05 - POSTAL" },
    { value: "06 - FERROVIARIA", label: "06 - FERROVIARIA" },
    { value: "07 - RODOVIARIA", label: "07 - RODOVIARIA" },
    { value: "08 - CONDUTO/REDE TRANSMISSAO", label: "08 - CONDUTO/REDE TRANSMISSAO" },
    { value: "09 - MEIOS PROPRIOS", label: "09 - MEIOS PROPRIOS" },
    { value: "10 - ENTRADA/SAIDA FICTA", label: "10 - ENTRADA/SAIDA FICTA" },
    { value: "11 - COURIER", label: "11 - COURIER" },
    { value: "12 - HANDCARRY", label: "12 - HANDCARRY" },
    { value: "13 - POR REBOQUE", label: "13 - POR REBOQUE" },
];

export const selectFinalidadeNfe = [
    { value: "1 - NFE NORMAL", label: "1 - NFE NORMAL" },
    { value: "2 - NFE COMPLEMENTAR", label: "2 - NFE COMPLEMENTAR" },
    { value: "3 - NFE DE AJUSTE", label: "3 - NFE DE AJUSTE" },
    { value: "4 - DEVOLUCAO DE MERCADORIA", label: "4 - DEVOLUCAO DE MERCADORIA" },
    { value: "5 - NOTA DE CREDITO", label: "5 - NOTA DE CREDITO" },
    { value: "6 - NOTA DE DEBITO", label: "6 - NOTA DE DEBITO" },
];

export const selectTipoEmissaoNfe = [
    { value: "1 - NORMAL", label: "1 - NORMAL" },
    { value: "2 - CONTINGENCIA FS", label: "2 - CONTINGENCIA FS" },
    { value: "3 - CONTINGENCIA SCAN", label: "3 - CONTINGENCIA SCAN" },
    { value: "4 - CONTINGENCIA DPEC", label: "4 - CONTINGENCIA DPEC" },
    { value: "5 - CONTINGENCIA FS-DA", label: "5 - CONTINGENCIA FS-DA" },
    { value: "6 - CONTINGENCIA SVC-AN", label: "6 - CONTINGENCIA SVC-AN" },
    { value: "7 - CONTINGENCIA SVC-RS", label: "7 - CONTINGENCIA SVC-RS" },
    { value: "9 - CONTINGENCIA OFF-LINE DA NFC-E", label: "9 - CONTINGENCIA OFF-LINE DA NFC-E" },
];

export const selectIntermediador = [
    { value: "0 - OPERACAO SEM INTERMEDIADOR", label: "0 - OPERACAO SEM INTERMEDIADOR" },
    { value: "1 - OPERACAO EM SITE OU PLATAFORMA DE TERCEIROS", label: "1 - OPERACAO EM SITE OU PLATAFORMA DE TERCEIROS" },
];

// NFS-e: itens dos DBComboBox do FormNfse do Firenet.
export const selectCstIss = [
    { value: "1 - TRIBUTACAO NO MUNICIPIO", label: "1 - TRIBUTACAO NO MUNICIPIO" },
    { value: "2 - TRIBUTACAO FORA DO MUNICIPIO", label: "2 - TRIBUTACAO FORA DO MUNICIPIO" },
    { value: "3 - ISENCAO", label: "3 - ISENCAO" },
    { value: "4 - EXPORTACAO", label: "4 - EXPORTACAO" },
    { value: "5 - IMUNE", label: "5 - IMUNE" },
    { value: "6 - EXIGIBILIDADE SUSPENSA POR DECISAO JUDICIAL", label: "6 - EXIGIBILIDADE SUSPENSA POR DECISAO JUDICIAL" },
    { value: "7 - EXIGIBILIDADE SUSPENSA POR PROC. ADMINISTRATIVO", label: "7 - EXIGIBILIDADE SUSPENSA POR PROC. ADMINISTRATIVO" },
    { value: "8 - ISS FIXO", label: "8 - ISS FIXO" },
];

export const selectRetencaoIss = [
    { value: "N - NORMAL", label: "N - NORMAL" },
    { value: "R - RETENCAO", label: "R - RETENCAO" },
    { value: "S - SUBSTITUICAO TRIBUTARIA", label: "S - SUBSTITUICAO TRIBUTARIA" },
];

export const selectRetencaoRespIss = [
    { value: "0 - TOMADOR", label: "0 - TOMADOR" },
    { value: "1 - PRESTADOR", label: "1 - PRESTADOR" },
    { value: "2 - INTERMEDIARIO", label: "2 - INTERMEDIARIO" },
    { value: "3 - NENHUM", label: "3 - NENHUM" },
];

export const selectFinalidadeNfse = [
    { value: "0 - NFS-E REGULAR", label: "0 - NFS-E REGULAR" },
];

// tipo de operacao com ente governamental da NFS-e (o da NF-e/venda tem outras opcoes).
export const selectGovernamentalOpNfse = [
    { value: "0 - NENHUM", label: "0 - NENHUM" },
    { value: "1 - FORNECIMENTO COM PAGAMENTO POSTERIOR", label: "1 - FORNECIMENTO COM PAGAMENTO POSTERIOR" },
    { value: "2 - RECEBIMENTO DE PAGAMENTO COM FORNECIMENTO JA REALIZADO", label: "2 - RECEBIMENTO DE PAGAMENTO COM FORNECIMENTO JA REALIZADO" },
    { value: "3 - FORNECIMENTO COM PAGAMENTO JA REALIZADO", label: "3 - FORNECIMENTO COM PAGAMENTO JA REALIZADO" },
    { value: "4 - RECEBIMENTO DO PAGAMENTO COM FORNECIMENTO POSTERIOR", label: "4 - RECEBIMENTO DO PAGAMENTO COM FORNECIMENTO POSTERIOR" },
];

// Parametros da empresa: itens dos DBComboBox do FormParametros do Firenet.
const opcoes = (lista) => lista.map(item => ({ value: item, label: item }));

export const selectAmbientes = [
    { value: "1", label: "1 - PRODUÇÃO" },
    { value: "2", label: "2 - HOMOLOGAÇÃO" },
];

export const selectHoras = opcoes(Array.from({ length: 24 }, (_, h) => `${String(h).padStart(2, '0')}:00:00`));

export const selectFusos = opcoes(['-12:00','-11:00','-10:00','-09:00','-08:00','-07:00','-06:00','-05:00','-04:30','-04:00','-03:30','-03:00',
    '-02:00','-01:00','+01:00','+02:00','+03:00','+03:30','+04:00','+04:30','+05:00','+05:30','+05:45','+06:00','+06:30','+07:00','+08:00',
    '+09:00','+09:30','+10:00','+11:00','+12:00','+13:00']);

export const selectVersaoNfe = opcoes(['4.00']);

export const selectVersaoCte = opcoes(['1.00','1.01','1.03','1.04','1.07','2.00','3.00','4.00']);

export const selectVersaoMdfe = opcoes(['1.00','3.00']);

export const selectValorPorcentagem = [
    { value: "V", label: "V - VALOR" },
    { value: "P", label: "P - PORCENTAGEM" },
];

export const selectBoletoPadrao = opcoes(['BOLETO PADRAO','BOLETO COM RECIBO DE ENTREGA']);

export const selectGnreReceita = opcoes([
    '100013 - ICMS COMUNICACAO',
    '100021 - ICMS ENERGIA ELETRICA',
    '100030 - ICMS TRANSPORTE',
    '100048 - ICMS SUBSTITUICAO TRIBUTARIA POR APURACAO',
    '100056 - ICMS IMPORTACAO',
    '100064 - ICMS AUTUACAO FISCAL',
    '100072 - ICMS PARCELAMENTO',
    '100099 - ICMS SUBSTITUICAO TRIBUTARIA POR OPERACAO',
    '100102 - ICMS CONSUMIDOR FINAL NAO CONTRIBUINTE OUTRA UF POR OPERACAO',
    '100110 - ICMS CONSUMIDOR FINAL NAO CONTRIBUINTE OUTRA UF POR APURACAO',
    '150010 - ICMS DIVIDA ATIVA',
    '500011 - MULTA POR INFRACAO A OBRIGACAO ACESSORIA',
    '600016 - TAXA',
]);

export const selectTipoDanfce = opcoes(['ACBRPOSPRINTER','FASTREPORT']);

export const selectLibSsl = opcoes(['libNone','libOpenSSL','libCapicom','libCapicomDelphiSoap','libWinCrypt','libCustom']);

export const selectLibCrypt = opcoes(['cryNone','cryOpenSSL','cryCapicom','cryWinCrypt']);

export const selectLibHttp = opcoes(['httpNone','httpWinINet','httpWinHttp','httpOpenSSL','httpIndy']);

export const selectLibXmlSign = opcoes(['xsNone','xsXmlSec','xsMsXml','xsMsXmlCapicom','xsLibXml2']);

export const selectProvedorNfse = opcoes(['proAbaco','proABase','proActcon','proAdm','proADPM','proAEG','proAgili','proAssessorPublico','proAsten',
    'proBauhaus','proBetha','proBHISS','proCenti','proCIGA','proCitta','proConam','proContass','proCoplan','proCTA','proCTAConsult','proDataSmart',
    'proDBSeller','proDeISS','proDesenvolve','proDigifred','proDSF','proeGoverneISS','proeISS','proEL','proEloTech','proEquiplano','proeReceita',
    'proEtherium','proFacundo','proFGMaiss','profintelISS','proFiorilli','proFisco','proFISSLex','proFuturize','proGeisWeb','progeNFe','proGestaoISS',
    'proGiap','proGinfes','proGiss','proGovBR','proGovDigital','proGoverna','proHorus','proiiBrasil','proInfisc','proIntertec','proIPM','proIsaneto',
    'proISSBarueri','proISSCamacari','proISSCambe','proISSCuritiba','proISSDigital','proISSDSF','proISSe','proISSFortaleza','proISSGoiania',
    'proISSIntel','proISSJoinville','proISSLegal','proISSLencois','proISSNatal','proISSNet','proISSPortoVelho','proISSRecife','proISSRio',
    'proISSSalvador','proISSSaoPaulo','proISSSJP','proISSVitoria','proLexsom','proLibre','proLink3','proMegaSoft','proMetropolisWeb','proMitra',
    'proModernizacaoPublica','proNEAInformatica','proNenhum','proNFSeBrasil','proNotaInteligente','proPadraoNacional','proPrescon','proPriMax',
    'proProdata','proPRODAUB','proPronim','proPublica','proPublicSoft','proRLZ','proSaatri','proSafeWeb','proSH3','proSiam','proSiapNet',
    'proSiappa','proSiapSistemas','proSiat','proSigCorp','proSigep','proSigISS','proSigISSWeb','proSilTecnologia','proSimple','proSimplISS',
    'proSintese','proSisPMJP','proSistemas4R','proSmarAPD','proSoftPlan','proSpeedGov','proSSInformatica','proSudoeste','proSysISS','proSystemPro',
    'proTcheInfo','proTecnos','proThema','proTinus','proTiplan','proTributus','proVersaTecnologia','proVirtual','proWebFisco','proWebISS']);

export const selectVersaoNfse = opcoes(['1.00','1.01','1.02','1.03','2.00','2.01','2.02','2.03','2.04']);

export const selectServicosPrint = opcoes(['A5 RETRATO','A5 PAISAGEM','A5 PAISAGEM 2 VIAS','A4 RETRATO','MATRICIAL']);

export const selectComissaoPor = [
    { value: "V", label: "V - VENDEDOR" },
    { value: "P", label: "P - PRODUTO" },
];

export const selectTabelaPreco = [
    { value: "V", label: "V - PREÇO DE VENDA" },
    ...opcoes(['1','2','3','4','5','6']),
];

export const selectCodigoExpresso = opcoes(['SISTEMA','FABRICANTE','BARRAS']);

export const selectVenderComposto = [
    { value: "S", label: "SIM" },
    { value: "N", label: "NÃO" },
    { value: "P", label: "PERGUNTAR" },
];

export const selectStatusTurma = [
    { value: "A", label: "ABERTA" },
    { value: "B", label: "BAIXADA" },
];

export const selectTipoCalendario = [
    { value: "NORMAL", label: "NORMAL" },
    { value: "COMPENSADA", label: "COMPENSADA" },
    { value: "FERIADO", label: "FERIADO" },
    { value: "OUTRO", label: "OUTRO" },
];

export const selectStatusMatricula = [
    { value: "A", label: "ABERTA" },
    { value: "B", label: "BAIXADA" },
    { value: "C", label: "CANCELADA" },
    { value: "D", label: "DESISTENTE" },
    { value: "P", label: "PRÉ-MATRÍCULA" },
    { value: "T", label: "TRANSFERIDA" },
];

export const selectSimNaoIndefinido = [
    { value: "S", label: "SIM" },
    { value: "N", label: "NÃO" },
    { value: "I", label: "INDEFINIDO" },
];

export const selectTipoAluno = [
    { value: "A", label: "ALUNO" },
    { value: "B", label: "BOLSISTA" },
    { value: "V", label: "VIP" },
];

export const selectTipoMatricula = [
    { value: "M", label: "MATRÍCULA" },
    { value: "R", label: "REMATRÍCULA" },
];

export const selectTipoPropriedade = [
    { value: "P - PROPRIO", label: "P - PROPRIO" },
    { value: "T - TERCEIRO", label: "T - TERCEIRO" },
];

export const selectTipoVeiculo = [
    { value: "0 - TRACAO", label: "0 - TRACAO" },
    { value: "1 - REBOQUE", label: "1 - REBOQUE" },
];

export const selectTipoRodado = [
    { value: "00 - NAO APLICAVEL", label: "00 - NAO APLICAVEL" },
    { value: "01 - TRUCK", label: "01 - TRUCK" },
    { value: "02 - TOCO", label: "02 - TOCO" },
    { value: "03 - CAVALO MECANICO", label: "03 - CAVALO MECANICO" },
    { value: "04 - VAN", label: "04 - VAN" },
    { value: "05 - UTILITARIO", label: "05 - UTILITARIO" },
    { value: "06 - OUTROS", label: "06 - OUTROS" },
];

export const selectTipoCarroceria = [
    { value: "00 - NAO APLICAVEL", label: "00 - NAO APLICAVEL" },
    { value: "01 - ABERTA", label: "01 - ABERTA" },
    { value: "02 - FECHADA/BAU", label: "02 - FECHADA/BAU" },
    { value: "03 - GRANELERA", label: "03 - GRANELERA" },
    { value: "04 - PORTA CONTAINER", label: "04 - PORTA CONTAINER" },
    { value: "05 - SIDER", label: "05 - SIDER" },
];

export const selectTipoProprietario = [
    { value: "0 - TAC AGREGADO", label: "0 - TAC AGREGADO" },
    { value: "1 - TAC INDEPENDENTE", label: "1 - TAC INDEPENDENTE" },
    { value: "2 - OUTROS", label: "2 - OUTROS" },
];

export const selectTipoEmissaoCte = [
    { value: "1 - NORMAL", label: "1 - NORMAL" },
    { value: "2 - CONTINGENCIA", label: "2 - CONTINGENCIA" },
    { value: "4 - EPEC", label: "4 - EPEC" },
    { value: "5 - CONTINGENCIA FSDA;", label: "5 - CONTINGENCIA FSDA;" },
    { value: "7 - AUTORIZACAO PELA SVC-RS", label: "7 - AUTORIZACAO PELA SVC-RS" },
    { value: "8 - AUTORIZACAO PELA SVC-SP", label: "8 - AUTORIZACAO PELA SVC-SP" },
];

export const selectFinalidadeCte = [
    { value: "0 - CTE NORMAL", label: "0 - CTE NORMAL" },
    { value: "1 - CTE DE COMPLEM. DE VALORES", label: "1 - CTE DE COMPLEM. DE VALORES" },
    { value: "2 - CTE DE ANULACAO DE VALORES", label: "2 - CTE DE ANULACAO DE VALORES" },
    { value: "3 - CTE SUBSTITUTO", label: "3 - CTE SUBSTITUTO" },
];

export const selectTipoServicoCte = [
    { value: "0 - NORMAL", label: "0 - NORMAL" },
    { value: "1 - SUBCONTRATACAO", label: "1 - SUBCONTRATACAO" },
    { value: "2 - REDESPACHO", label: "2 - REDESPACHO" },
    { value: "3 - REDESPACHO INTERMEDIARIO", label: "3 - REDESPACHO INTERMEDIARIO" },
    { value: "4 - SERVICO VINCULADO A MULTIMODAL", label: "4 - SERVICO VINCULADO A MULTIMODAL" },
];

export const selectModalCte = [
    { value: "01 - RODOVIARIO", label: "01 - RODOVIARIO" },
    { value: "02 - AEREO", label: "02 - AEREO" },
    { value: "03 - AQUAVIARIO", label: "03 - AQUAVIARIO" },
    { value: "04 - FERROVIARIO", label: "04 - FERROVIARIO" },
    { value: "05 - DUTOVIARIO", label: "05 - DUTOVIARIO" },
    { value: "06 - MULTIMODAL", label: "06 - MULTIMODAL" },
];

export const selectFormaPagtoServico = [
    { value: "0 - PAGO", label: "0 - PAGO" },
    { value: "1 - A PAGAR", label: "1 - A PAGAR" },
    { value: "2 - OUTROS", label: "2 - OUTROS" },
];

export const selectPagoPor = [
    { value: "R", label: "REMETENTE" },
    { value: "D", label: "DESTINATÁRIO" },
];

export const selectEntregaData = [
    { value: "0 - SEM DATA DEFINIDA", label: "0 - SEM DATA DEFINIDA" },
    { value: "1 - NA DATA", label: "1 - NA DATA" },
    { value: "2 - ATE A DATA", label: "2 - ATE A DATA" },
    { value: "3 - A PARTIR DA DATA", label: "3 - A PARTIR DA DATA" },
    { value: "4 - NO PERIODO", label: "4 - NO PERIODO" },
];

export const selectEntregaHora = [
    { value: "0 - SEM HORA DEFINIDA", label: "0 - SEM HORA DEFINIDA" },
    { value: "1 - NO HORARIO", label: "1 - NO HORARIO" },
    { value: "2 - ATE O HORARIO", label: "2 - ATE O HORARIO" },
    { value: "3 - A PARTIR DO HORARIO", label: "3 - A PARTIR DO HORARIO" },
    { value: "4 - NO PERIODO", label: "4 - NO PERIODO" },
];

export const selectSeguroCte = [
    { value: "0 - REMETENTE", label: "0 - REMETENTE" },
    { value: "1 - EXPEDIDOR", label: "1 - EXPEDIDOR" },
    { value: "2 - RECEBEDOR", label: "2 - RECEBEDOR" },
    { value: "3 - DESTINATARIO", label: "3 - DESTINATARIO" },
    { value: "4 - EMITENTE DO CTE", label: "4 - EMITENTE DO CTE" },
    { value: "5 - TOMADOR", label: "5 - TOMADOR" },
];

export const selectTomadorCte = [
    { value: "0 - REMETENTE", label: "0 - REMETENTE" },
    { value: "1 - EXPEDIDOR", label: "1 - EXPEDIDOR" },
    { value: "2 - RECEBEDOR", label: "2 - RECEBEDOR" },
    { value: "3 - DESTINATARIO", label: "3 - DESTINATARIO" },
    { value: "4 - OUTROS", label: "4 - OUTROS" },
];

export const selectLotacao = [
    { value: "0 - NAO", label: "0 - NAO" },
    { value: "1 - SIM", label: "1 - SIM" },
];

export const selectAereoTarifaClasse = [
    { value: "M - TARIFA MINIMA", label: "M - TARIFA MINIMA" },
    { value: "G - TARIFA GERAL", label: "G - TARIFA GERAL" },
    { value: "E - TARIFA ESPECIFICA", label: "E - TARIFA ESPECIFICA" },
];

export const selectTipoNotaCte = [
    { value: "1 - NOTA FISCAL", label: "1 - NOTA FISCAL" },
    { value: "2 - NOTA FISCAL ELETRONICA", label: "2 - NOTA FISCAL ELETRONICA" },
    { value: "3 - OUTROS", label: "3 - OUTROS" },
];

export const selectTipoOutrosCte = [
    { value: "00 - DECLARACAO", label: "00 - DECLARACAO" },
    { value: "99 - OUTROS", label: "99 - OUTROS" },
];

export const selectUnidadeMedidaCte = [
    { value: "00 - M3", label: "00 - M3" },
    { value: "01 - KG", label: "01 - KG" },
    { value: "02 - TON", label: "02 - TON" },
    { value: "03 - UNIDADE", label: "03 - UNIDADE" },
    { value: "04 - LITROS", label: "04 - LITROS" },
    { value: "05 - MMBTU", label: "05 - MMBTU" },
];

// status do seguro (TBSegurosAfterInsert do Firenet): P proposta, A apolice, C cancelada, I inutilizada.
export const selectStatusSeguro = [
    { value: "P", label: "PROPOSTA" },
    { value: "A", label: "APÓLICE" },
    { value: "C", label: "CANCELADA" },
    { value: "I", label: "INUTILIZADA" },
];

export const selectOrigemSeguro = [
    { value: "N", label: "NOVA PROPOSTA" },
    { value: "R", label: "RENOVAÇÃO" },
];

// dia de vencimento das parcelas do seguro (DBComboBox5 do FormSeguros): 0 = a partir da emissao.
export const selectDiaPreferencial = Array.from({ length: 29 }, (_, i) => ({ value: String(i), label: String(i) }));

// ordens de servico (FormServicos do Firenet).
export const selectStatusServico = [
    { value: "A", label: "ABERTA" },
    { value: "F", label: "FINALIZADA" },
    { value: "B", label: "BAIXADA" },
];

// DBComboBox1 do FormServicos.
export const selectAndamentoServico = opcoes(['AGUARDANDO APROVACAO','AGUARDANDO INICIO','AGUARDANDO RETIRADA','EM TRABALHO','FINALIZADA','PAUSADA']);

// data usada no periodo da pesquisa e dos relatorios das ordens de servico.
export const selectDataServico = [
    { value: "ENTRADA", label: "ENTRADA" },
    { value: "PREVISAO", label: "PREVISÃO" },
    { value: "SAIDA", label: "SAÍDA" },
    { value: "TECNICO", label: "TÉCNICO" },
];

// status dos relatorios das ordens de servico (ServicosRel).
export const selectStatusServicoRel = opcoes(['TODAS','ABERTAS','FINALIZADAS','BAIXADAS']);

// status do item do checklist da OS (PickList do FormServicosCheck). cor = variante do PettBadge nas grades.
export const selectStatusChecklist = [
    { value: "N", label: "NENHUM", cor: "neutral" },
    { value: "O", label: "OK", cor: "green" },
    { value: "A", label: "ALERTA", cor: "orange" },
    { value: "D", label: "DEFEITO", cor: "red" },
];
