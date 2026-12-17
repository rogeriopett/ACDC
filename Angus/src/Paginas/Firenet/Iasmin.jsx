//Atualizacoes:
//2026.11.30 - Criada a partir do FormIasminConsulta/FormIasminConfig do Firenet (rota firenet/iasmin do Phill): consultas com IA.
//2026.11.30 - Configuracao: botao Criar usuario de leitura (op criarusuario, CriarUsuarioDaIAsmin1Click do Firenet).
//2026.11.30 - Texto da configuracao: o usuario de leitura e o IASMIN (antes citava IA_LEITURA).
//2026.11.30 - Configuracao sem usuario/senha de leitura (sempre IASMIN); chave da API em texto, carregada do servidor.
//2026.11.30 - Resultado: cabecalho das colunas numericas e de moeda alinhado a direita, como os valores.
//2026.12.09 - Avisos no PettAlert do pacote (antes div com as classes alert do Bootstrap).
//2026.12.16 - Pergunta pela URL (?pergunta=, vinda da pagina inicial): preenche e consulta ao abrir.
//2026.12.16 - SQL gerado fora da tela: botao Ver SQL abre um modal com o SQL (editavel) e o Executar.
//2026.12.16 - Pergunta da URL consultada uma vez so (o StrictMode roda o efeito duas vezes e gravava dois historicos).
import { useContext, useEffect, useMemo, useRef, useState } from 'react';
import { useSearchParams } from 'react-router-dom';

import { PettAlert } from 'pett-componentes';
import { PettButton } from 'pett-componentes';
import { PettColumn } from 'pett-componentes';
import { PettFieldDrop } from 'pett-componentes';
import { PettFieldText } from 'pett-componentes';
import { PettFieldTextArea } from 'pett-componentes';
import { PettGrid } from 'pett-componentes';
import { PettIf } from 'pett-componentes';
import { PettMensagem } from 'pett-componentes';
import { PettModal } from 'pett-componentes';
import { PettTab } from 'pett-componentes';
import { PettTabPanel } from 'pett-componentes';

import Api from '../../Api';
import { AuthContext } from '../../Contextos/Auth';
import { useListagem } from '../../Hooks/useListagem';
import BarraOpcoes from '../../Componentes/BarraOpcoes';
import BarraSuperior from '../../Componentes/BarraSuperior';
import ColunaCentral from '../../Componentes/ColunaCentral';
import Loading from '../../Componentes/Loading';
import Rodape from '../../Componentes/Rodape';
import Sentinela from '../../Componentes/Sentinela';
import { formatarDataStr, formatarDataStr2, formatarHora, formatarMoedaStr, tratarCatch } from '../../Funcoes';

const ENDPOINT = 'firenet/iasmin';

// o useListagem manda op=listar; o filtro "op" substitui pelo historico (formData.set).
const filtroHistorico = { op: 'historico' };

const configVazia = {
    PROVEDOR: '0', MODELO: '', CHAVEAPI: '', URLBASE: '', ESFORCO: '', CONTEXTO: '0',
    MAXLINHAS: '500', TEMPOIA: '180', TEMPOSQL: '60',
};

// valor de uma celula do resultado, pelo tipo que o Phill devolve em COLUNAS.
const formatarValor = (valor, tipo) => {
    if (valor===null || valor===undefined) return '';
    switch (tipo) {
        case 'moeda':    return formatarMoedaStr(valor);
        case 'numero':   return Number(valor).toLocaleString('pt-BR', { maximumFractionDigits: 8 });
        case 'data':     return formatarDataStr(valor);
        case 'datahora': return `${formatarDataStr(String(valor).substring(0,10))} ${String(valor).substring(11)}`;
        default:         return String(valor);
    }
};

// CSV separado por ";" com BOM (o Excel abre os acentos), como o BtnExportarClick do Firenet.
const exportarCsv = (resultado) => {
    const campo = (v) => '"' + String(v ?? '').replace(/"/g, '""') + '"';
    const valorCsv = (v, tipo) => {
        if (v===null || v===undefined) return '';
        if (tipo==='moeda' || tipo==='numero') return String(v).replace('.', ',');
        return formatarValor(v, tipo);
    };
    const linhas = [resultado.COLUNAS.map(c => campo(c.NOME)).join(';')];
    resultado.LINHAS.forEach(linha => linhas.push(linha.map((v, i) => campo(valorCsv(v, resultado.COLUNAS[i].TIPO))).join(';')));
    const blob = new Blob(['﻿' + linhas.join('\r\n')], { type: 'text/csv;charset=utf-8' });
    const url = URL.createObjectURL(blob);
    const a = document.createElement('a');
    a.href = url;
    a.download = 'consulta_ia.csv';
    a.click();
    URL.revokeObjectURL(url);
};

function Iasmin() {
    const { logout, empresaSelecionada } = useContext(AuthContext);
    const { listagem: historico, carregando: carregandoHistorico, carregarMais, final, listar: listarHistorico, erro: erroHistorico } = useListagem(ENDPOINT, 'Iasmin historico', logout);
    const [ aba, setAba ] = useState(0);
    const [ consulta, setConsulta ] = useState({ PERGUNTA: '', SQL: '' });
    const [ explicacao, setExplicacao ] = useState('');
    const [ erroSQL, setErroSQL ] = useState('');
    const [ moeda, setMoeda ] = useState([]);   // colunas em R$ informadas pela IA (mantidas para o "Executar SQL")
    const [ resultado, setResultado ] = useState(null);
    const [ status, setStatus ] = useState('Pronto.');
    const [ ocupado, setOcupado ] = useState(false);
    const [ showConfig, setShowConfig ] = useState(false);
    const [ showSql, setShowSql ] = useState(false);
    const [ config, setConfig ] = useState(configVazia);
    const [ searchParams, setSearchParams ] = useSearchParams();
    const perguntaUrlLida = useRef(false);
    const [ infoConfig, setInfoConfig ] = useState(null);   // opcoes dos combos, chave/senha informadas e pendencia

    async function chamar(op, extras = {}) {
        const formData = new FormData();
        formData.set('op', op);
        formData.set('empresa', empresaSelecionada.value);
        for (const campo in extras) formData.set(campo, extras[campo] ?? '');
        const response = await Api.post(ENDPOINT, formData);
        if (response.data.erro==='S') throw response;
        return response.data.msg;
    }

    useEffect(() => {
        // pergunta vinda da pagina inicial: sai da URL (para nao repetir ao recarregar) e ja consulta.
        const inicial = (searchParams.get('pergunta') || '').trim();
        if (inicial && !perguntaUrlLida.current) {
            perguntaUrlLida.current = true;
            setSearchParams({}, { replace: true });
            setConsulta(prev => ({ ...prev, PERGUNTA: inicial }));
            perguntar(inicial);
        } else if (!inicial)
            listarHistorico(filtroHistorico, true);
        //eslint-disable-next-line
    },[]);

    // texto da barra de status, como o ExecutarSQL do Firenet.
    function montarStatus(dados, uso) {
        const r = dados.RESULTADO;
        const partes = [];
        if (r) partes.push(`${r.TOTAL} linha(s)${r.LIMITADO==='S' ? ` (limitado a ${r.MAXLINHAS})` : ''} em ${r.TEMPO} s`);
        if (uso) partes.push(uso);
        return partes.join(' | ') || 'Pronto.';
    }

    async function perguntar(texto) {
        const pergunta = (typeof texto === 'string' ? texto : consulta.PERGUNTA).trim();
        if (!pergunta || ocupado) return;
        setOcupado(true);
        setStatus('Consultando a IA...');
        setExplicacao('');
        setErroSQL('');
        setResultado(null);
        setConsulta(prev => ({ ...prev, SQL: '' }));
        try {
            const dados = await chamar('perguntar', { PERGUNTA: pergunta });
            setConsulta(prev => ({ ...prev, SQL: dados.SQL }));
            setExplicacao(dados.EXPLICACAO + (dados.CORRIGIDO==='S' ? ' (o banco recusou o primeiro SQL e a IA corrigiu)' : ''));
            setMoeda(dados.MOEDA || []);
            setErroSQL(dados.ERROSQL);
            setResultado(dados.RESULTADO);
            setStatus(montarStatus(dados, dados.USO));
        } catch (error) {
            setStatus('Erro.');
            tratarCatch('Iasmin perguntar', error, logout);
        }
        setOcupado(false);
        listarHistorico(filtroHistorico, true);
    }

    async function executar() {
        if (!consulta.SQL.trim() || ocupado) return;
        setOcupado(true);
        setStatus('Executando a consulta...');
        setErroSQL('');
        try {
            const dados = await chamar('executar', { SQL: consulta.SQL, MOEDA: moeda.join(',') });
            setConsulta(prev => ({ ...prev, SQL: dados.SQL }));
            setResultado(dados.RESULTADO);
            setStatus(montarStatus(dados, ''));
            setShowSql(false);
        } catch (error) {
            setResultado(null);
            setStatus('Erro.');
            tratarCatch('Iasmin executar', error, logout);
        }
        setOcupado(false);
    }

    // Ctrl+Enter pergunta, como o MemoPerguntaKeyDown do Firenet.
    const teclaPergunta = (e) => {
        if (e.key==='Enter' && e.ctrlKey) {
            e.preventDefault();
            perguntar();
        }
    };

    // historico: clique na linha traz a pergunta (DBGrid1DblClick do Firenet).
    const selecionarHistorico = (linha) => {
        setConsulta(prev => ({ ...prev, PERGUNTA: linha.IAL_PERGUNTA || '' }));
        setAba(0);
    };

    // ---------- configuracao (FormIasminConfig) ----------

    function preencherConfig(dados) {
        setInfoConfig(dados);
        setConfig({
            ...configVazia,
            PROVEDOR: dados.PROVEDOR, MODELO: dados.MODELO, URLBASE: dados.URLBASE, ESFORCO: dados.ESFORCO,
            CONTEXTO: dados.CONTEXTO, MAXLINHAS: dados.MAXLINHAS, TEMPOIA: dados.TEMPOIA, TEMPOSQL: dados.TEMPOSQL,
            CHAVEAPI: dados.CHAVEAPI,
        });
    }

    async function abrirConfig() {
        try {
            preencherConfig(await chamar('configuracao'));
            setShowConfig(true);
        } catch (error) {
            tratarCatch('Iasmin configuracao', error, logout);
        }
    }

    const dadosConfig = () => config;

    async function testarConexao() {
        PettMensagem.carregando('Testando a conexão com a IA...');
        try {
            const msg = await chamar('testarconexao', dadosConfig());
            PettMensagem.fechar();
            PettMensagem.sucesso('Yessss!', msg);
        } catch (error) {
            PettMensagem.fechar();
            tratarCatch('Iasmin testarconexao', error, logout);
        }
    }

    async function salvarConfig() {
        try {
            const dados = await chamar('salvarconfig', dadosConfig());
            preencherConfig(dados);
            setShowConfig(false);
            if (dados.PENDENCIA)
                PettMensagem.aviso('Configuração gravada', 'A IA ainda não vai funcionar: ' + dados.PENDENCIA);
            else
                PettMensagem.sucesso('Yessss!', 'Configuração gravada.');
        } catch (error) {
            tratarCatch('Iasmin salvarconfig', error, logout);
        }
    }

    // cria o usuario de leitura IASMIN no Firebird e atualiza as permissoes (CriarUsuarioDaIAsmin1Click do FormSQLEditor do Firenet).
    // Nao mexe na configuracao: o que estiver editado no modal continua.
    async function criarUsuario() {
        const confirmou = await PettMensagem.confirmar('Criar usuário de leitura?', 'Criar o usuário IASMIN (se não existir) e atualizar as permissões de leitura nesta empresa?');
        if (!confirmou) return;
        PettMensagem.carregando('Configurando o usuário de leitura...');
        try {
            const msg = await chamar('criarusuario');
            PettMensagem.fechar();
            PettMensagem.sucesso('Yessss!', msg);
        } catch (error) {
            PettMensagem.fechar();
            tratarCatch('Iasmin criarusuario', error, logout);
        }
    }

    const anthropic = config.PROVEDOR==='0';
    const compativel = config.PROVEDOR==='3';

    // linhas do resultado como objetos (c0, c1...) para o PettGrid; as colunas podem repetir nome.
    const linhasGrid = useMemo(() => (resultado?.LINHAS || []).map(linha => {
        const obj = {};
        linha.forEach((v, i) => { obj['c'+i] = v; });
        return obj;
    }), [resultado]);

    return <>
        <BarraSuperior />
        <BarraOpcoes titulo="IAsmin - Consultas com IA" linkBack="/">
            <PettButton caption={ocupado ? 'Consultando...' : 'Perguntar'} icone={ocupado ? 'loading_white' : 'search'} animado={ocupado} click={perguntar} disabled={ocupado}/>
            <PettButton caption="Ver SQL" icone="eye" click={() => setShowSql(true)} disabled={ocupado}/>
            <PettButton caption="Exportar CSV" icone="download1" click={() => exportarCsv(resultado)} disabled={ocupado || !resultado?.LINHAS?.length}/>
            <PettButton caption="Configuração" icone="gear" click={abrirConfig} disabled={ocupado}/>
        </BarraOpcoes>

        <ColunaCentral left="false" right="false" className="container-fluid pt-3">
            <PettTab activeIndex={aba} onTabChange={setAba} renderAllPanels>
                <PettTabPanel header="Consulta">
                    <div className="row g-1">
                        <PettFieldTextArea size="col-12" label="PERGUNTA (CTRL+ENTER PERGUNTA)" name="PERGUNTA" value={consulta.PERGUNTA} set={setConsulta} rows={3} readOnly={ocupado} onKeyDown={teclaPergunta}/>
                        <PettIf condicional={explicacao!==''}>
                            <div className="col-12 small mt-1">{explicacao}</div>
                        </PettIf>
                    </div>
                    <PettIf condicional={!!erroSQL}>
                        <PettAlert variant="red" className="mt-2" style={{ whiteSpace: 'pre-wrap' }}>{erroSQL}</PettAlert>
                    </PettIf>
                    <div className="small mt-4">{status}</div>
                    <Loading status={ocupado}/>
                    <PettIf condicional={!ocupado && !!resultado}>
                        <PettGrid className="mt-2" listagem={linhasGrid} emptyMessage="Nenhuma linha." stripedRows resizableColumns scrollHeight="60vh">
                            {(resultado?.COLUNAS || []).map((c, i) =>
                                <PettColumn key={i} field={'c'+i} header={c.NOME} sortable
                                    align={['moeda','numero','inteiro'].includes(c.TIPO) ? 'right' : 'left'}
                                    alignHeader={['moeda','numero','inteiro'].includes(c.TIPO) ? 'right' : 'left'}
                                    body={(rowData) => formatarValor(rowData['c'+i], c.TIPO)}/>
                            )}
                        </PettGrid>
                    </PettIf>
                </PettTabPanel>

                <PettTabPanel header="Histórico">
                    <PettGrid className="mt-2" listagem={historico} rowSelect={selecionarHistorico} emptyMessage="Nenhuma consulta registrada.">
                        <PettColumn field="IAL_DTCADASTRO" header="Data" body={(rowData) => formatarDataStr2(rowData,'IAL_DTCADASTRO')} align="center" alignHeader="center"/>
                        <PettColumn field="IAL_HRCADASTRO" header="Hora" body={(rowData) => formatarHora(rowData.IAL_HRCADASTRO)} align="center" alignHeader="center"/>
                        <PettColumn field="IAL_USUARIO" header="Usuário"/>
                        <PettColumn field="IAL_ETAPA" header="Etapa"/>
                        <PettColumn field="IAL_PERGUNTA" header="Pergunta"/>
                        <PettColumn field="IAL_ERRO" header="Erro"/>
                        <PettColumn field="IAL_MODELO" header="Modelo"/>
                        <PettColumn field="IAL_ENTRADA" header="Entrada" align="right" alignHeader="right"/>
                        <PettColumn field="IAL_CACHE" header="Cache" align="right" alignHeader="right"/>
                        <PettColumn field="IAL_SAIDA" header="Saída" align="right" alignHeader="right"/>
                    </PettGrid>
                    <Sentinela onIntersect={() => carregarMais('', filtroHistorico)} carregando={carregandoHistorico} final={final} length={historico.length} erro={erroHistorico} />
                </PettTabPanel>
            </PettTab>
        </ColunaCentral>
        <Rodape />

        {/* SQL gerado pela IA: pode ser editado e executado de novo (sem chamar a IA). */}
        <PettModal show={showSql} title="SQL gerado" size="lg" fechar={false}>
            <div className="row g-1">
                <PettFieldTextArea size="col-12" label="SQL (PODE SER EDITADO E EXECUTADO)" name="SQL" value={consulta.SQL} set={setConsulta} rows={14} font="font-monospace" quebrarLinha={false} readOnly={ocupado}/>
            </div>
            <PettIf condicional={!!erroSQL}>
                <PettAlert variant="red" className="mt-2" style={{ whiteSpace: 'pre-wrap' }}>{erroSQL}</PettAlert>
            </PettIf>
            <PettModal.Footer>
                <div className="w-100 d-flex justify-content-end gap-1">
                    <PettButton caption={ocupado ? 'Executando...' : 'Executar'} icone={ocupado ? 'loading_white' : 'play_circled'} animado={ocupado} click={executar} disabled={ocupado || !consulta.SQL.trim()}/>
                    <PettButton caption="Fechar" icone="cancel" click={() => setShowSql(false)} disabled={ocupado}/>
                </div>
            </PettModal.Footer>
        </PettModal>

        <PettModal show={showConfig} title="Configuração da IA" size="lg" fechar={false}>
            <div className="row g-1">
                <PettFieldDrop size="col-md-6 col-12" label="PROVEDOR" name="PROVEDOR" value={config.PROVEDOR} set={setConfig} options={infoConfig?.PROVEDORES || []}/>
                <PettFieldText size="col-md-6 col-12" label={anthropic ? `MODELO (VAZIO = ${infoConfig?.MODELO_PADRAO ?? ''})` : 'MODELO'} name="MODELO" value={config.MODELO} set={setConfig} length="40"/>
                <PettFieldText size="col-12" label={compativel ? 'CHAVE DA API (OPCIONAL)' : 'CHAVE DA API'} name="CHAVEAPI" value={config.CHAVEAPI} set={setConfig}/>
                <PettIf condicional={compativel}>
                    <PettFieldText size="col-12" label="URL DO SERVIDOR (EX.: HTTP://LOCALHOST:11434/V1)" name="URLBASE" value={config.URLBASE} set={setConfig} length="200"/>
                </PettIf>
                <PettIf condicional={anthropic}>
                    <PettFieldDrop size="col-md-6 col-12" label="ESFORÇO" name="ESFORCO" value={config.ESFORCO} set={setConfig} options={infoConfig?.ESFORCOS || []}/>
                </PettIf>
                <PettFieldDrop size="col-md-6 col-12" label="ENVIO DO CONTEXTO" name="CONTEXTO" value={config.CONTEXTO} set={setConfig} options={infoConfig?.MODOS || []}/>
                <PettFieldText size="col-md-4 col-12" label="MÁXIMO DE LINHAS" name="MAXLINHAS" value={config.MAXLINHAS} set={setConfig} keyfilter="int"/>
                <PettFieldText size="col-md-4 col-6" label="TEMPO LIMITE DA IA (S)" name="TEMPOIA" value={config.TEMPOIA} set={setConfig} keyfilter="int"/>
                <PettFieldText size="col-md-4 col-6" label="TEMPO LIMITE DA CONSULTA (S)" name="TEMPOSQL" value={config.TEMPOSQL} set={setConfig} keyfilter="int"/>
                <div className="col-12 small text-muted mt-2">
                    A configuração vale para todos os usuários desta empresa.
                    As consultas rodam sempre com o usuário de leitura IASMIN: use <b>Criar usuário de leitura</b> uma vez em cada empresa e de novo quando a base ganhar tabelas.
                </div>
                <PettIf condicional={!!infoConfig?.PENDENCIA}>
                    <PettAlert variant="orange" className="col-12 mt-2">{infoConfig?.PENDENCIA}</PettAlert>
                </PettIf>
            </div>
            <PettModal.Footer>
                <div className="w-100 d-flex justify-content-end gap-1">
                    <PettButton caption="Criar usuário de leitura" icone="user_group" click={criarUsuario}/>
                    <PettButton caption="Testar conexão" icone="flash_green" click={testarConexao}/>
                    <PettButton caption="Salvar" icone="checkmark" click={salvarConfig}/>
                    <PettButton caption="Cancelar" icone="cancel" click={() => setShowConfig(false)}/>
                </div>
            </PettModal.Footer>
        </PettModal>
    </>
}

export default Iasmin;
