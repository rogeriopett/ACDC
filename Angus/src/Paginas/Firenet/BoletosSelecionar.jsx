//Atualizacoes:
//2026.12.08 - Criado a partir do FormBoletosSelecionar do Firenet: filtra os boletos (op selecao), passa para a grade de selecionados
//             (clique na linha ou os botoes de todos) e imprime todos num PDF (op imprimirselecao) ou envia por e-mail (op emailselecao)
//             ou WhatsApp (op enviarboletos de firenet/whatsapp), um envio por cliente, com as mensagens do andamento. Com "Confirmar
//             os destinatarios", mostra os e-mails/fones de cada cliente para conferir antes de enviar (o InputBox do Firenet).
//2026.12.09 - Prop iniciais: boletos que ja abrem selecionados (os gerados pela NF-e, como o PngBitBtn5.Click do Firenet).
import { useContext, useState } from 'react';

import { PettButton } from 'pett-componentes';
import { PettColumn } from 'pett-componentes';
import { PettFieldCheck } from 'pett-componentes';
import { PettFieldDate } from 'pett-componentes';
import { PettFieldDrop } from 'pett-componentes';
import { PettFieldLoc } from 'pett-componentes';
import { PettFieldText } from 'pett-componentes';
import { PettGrid } from 'pett-componentes';
import { PettIf } from 'pett-componentes';
import { PettMensagem } from 'pett-componentes';
import { PettModal } from 'pett-componentes';

import Api from '../../Api';
import { AuthContext } from '../../Contextos/Auth';
import { useLocalizar, CLIENTES, CONTAS } from '../../Hooks/useLocalizar';
import { useRelatorio } from '../../Hooks/useRelatorio';
import ClientesLoc from '../../Componentes/Localizadores/ClientesLoc';
import ContasLoc from '../../Componentes/Localizadores/ContasLoc';
import { formatarDataFb, formatarDataStr2, formatarMoeda, formatarMoedaStr, primeiroDiaMes, tratarCatch, ultimoDiaMes } from '../../Funcoes';

const opcoes = (lista) => lista.map((item) => ({ value: item, label: item }));
const selectData = opcoes(['CADASTRO', 'VENCIMENTO', 'PAGAMENTO']);
const selectStatus = opcoes(['TODOS', 'ABERTOS', 'BAIXADOS', 'CANCELADOS']);
const mapaCliente = { BOL_CLIENTE: 'CLI_CODIGO', CLI_NOME: 'CLI_NOME' };
const mapaConta = { BOL_CONTA: 'CON_CODIGO', CON_NOME: 'CON_NOME' };
const nomeStatus = { A: 'ABERTO', B: 'BAIXADO', C: 'CANCELADO' };

// valores iniciais do FormCreate do Firenet: mes atual, data de vencimento e so os abertos.
const filtrosIniciais = () => ({
    DATA: 'VENCIMENTO', DATAINICIAL: formatarDataFb(primeiroDiaMes()), DATAFINAL: formatarDataFb(ultimoDiaMes()), STATUS: 'ABERTOS',
    BOL_CODIGO: '', BOL_CONTA: '', CON_NOME: '', BOL_CLIENTE: '', CLI_NOME: '',
});

function BoletosSelecionar(props) {
    const { showModal, onCloseModal } = props;
    const { logout, empresaSelecionada } = useContext(AuthContext);
    const { localizar, selecionar } = useLocalizar();
    const { imprimir } = useRelatorio('firenet/boletos', 'BoletosSelecionar imprimir');
    const [ filtros, setFiltros ] = useState(filtrosIniciais);
    const [ disponiveis, setDisponiveis ] = useState([]);
    const [ selecionados, setSelecionados ] = useState(() => props.iniciais ?? []); // o componente e montado so com o modal aberto
    const [ opcoesEnvio, setOpcoesEnvio ] = useState({ CONFIRMAR: false });
    const [ confirmacao, setConfirmacao ] = useState(null); // { tipo, grupos } para conferir os destinatarios antes de enviar
    const [ destinos, setDestinos ] = useState({});         // D0, D1...: e-mails ou numero de cada grupo na confirmacao
    const [ log, setLog ] = useState([]);
    const [ processando, setProcessando ] = useState(false);
    const [ showLoc, setShowLoc ] = useState('');

    async function chamar(endpoint, op, campos) {
        const formData = new FormData();
        formData.set('op', op);
        formData.set('empresa', empresaSelecionada.value);
        Object.entries(campos).forEach(([ campo, valor ]) => formData.set(campo, valor ?? ''));
        const response = await Api.post(endpoint, formData);
        if (response.data.erro === 'S') throw response;
        return response.data.msg;
    }

    // PngBitBtn7Click + CarregarBoletos: a nova consulta limpa a selecao.
    async function filtrar() {
        try {
            const lista = await chamar('firenet/boletos', 'selecao', {
                DATA: filtros.DATA, DATAINICIAL: formatarDataFb(filtros.DATAINICIAL), DATAFINAL: formatarDataFb(filtros.DATAFINAL),
                STATUS: filtros.STATUS, BOL_CODIGO: filtros.BOL_CODIGO, BOL_CONTA: filtros.CON_NOME ? filtros.BOL_CONTA : '',
                BOL_CLIENTE: filtros.CLI_NOME ? filtros.BOL_CLIENTE : '',
            });
            setDisponiveis(lista ?? []);
            setSelecionados([]);
            setLog([]);
            setConfirmacao(null);
        } catch (error) {
            tratarCatch('BoletosSelecionar selecao', error, logout);
        }
    }

    const ordenar = (lista) => [...lista].sort((a, b) => String(a.BOL_NOME).localeCompare(String(b.BOL_NOME)) || String(a.BOL_DTVENCIMENTO).localeCompare(String(b.BOL_DTVENCIMENTO)));
    const selecionarUm = (linha) => { setDisponiveis((d) => d.filter((x) => x.BOL_CODIGO !== linha.BOL_CODIGO)); setSelecionados((s) => [...s, linha]); };
    const removerUm = (linha) => { setSelecionados((s) => s.filter((x) => x.BOL_CODIGO !== linha.BOL_CODIGO)); setDisponiveis((d) => ordenar([...d, linha])); };
    const selecionarTodos = () => { setSelecionados((s) => [...s, ...disponiveis]); setDisponiveis([]); };
    const removerTodos = () => { setDisponiveis((d) => ordenar([...d, ...selecionados])); setSelecionados([]); };

    const codigos = () => selecionados.map((b) => b.BOL_CODIGO).join(',');
    const qtdeContas = () => new Set(selecionados.map((b) => b.BOL_CONTA)).size;
    const qtdeClientes = () => new Set(selecionados.map((b) => b.BOL_CLIENTE)).size;
    const totalSelecionado = selecionados.reduce((soma, b) => soma + Number(b.BOL_VALORTOTAL || 0), 0);

    // as checagens do Firenet antes de imprimir/enviar.
    function conferir(acao) {
        if (selecionados.length === 0) { PettMensagem.aviso('Atenção', 'Nenhum boleto selecionado.'); return false; }
        if (qtdeContas() > 1) { PettMensagem.aviso('Atenção', 'Não é possível ' + acao + ' boletos de várias contas simultaneamente.'); return false; }
        return true;
    }

    // PngBitBtn1Click: um PDF com todos os selecionados.
    async function imprimirSelecionados() {
        if (!conferir('imprimir')) return;
        if (qtdeClientes() > 1) {
            const continuar = await PettMensagem.confirmar('Vários clientes', 'Existem boletos de mais de um cliente selecionados. Deseja continuar?');
            if (!continuar) return;
        }
        imprimir({ op: 'imprimirselecao', CODIGOS: codigos() });
    }

    // PngBitBtn8Click/PngBitBtn9Click: um envio por cliente.
    async function iniciarEnvio(tipo) {
        if (!conferir('enviar')) return;
        try {
            const grupos = (await chamar('firenet/boletos', 'gruposselecao', { CODIGOS: codigos() }) ?? [])
                .map((g) => ({ ...g, DESTINO: tipo === 'email' ? (g.EMAILS ?? '') : (g.FONE ?? '') }));
            if (opcoesEnvio.CONFIRMAR) {
                setDestinos(Object.fromEntries(grupos.map((g, i) => ['D' + i, g.DESTINO])));
                setConfirmacao({ tipo, grupos });
            } else enviarGrupos(tipo, grupos);
        } catch (error) {
            tratarCatch('BoletosSelecionar gruposselecao', error, logout);
        }
    }

    async function enviarGrupos(tipo, grupos) {
        setConfirmacao(null);
        setProcessando(true);
        const linhas = [];
        const registrar = (texto) => { linhas.push(texto); setLog([...linhas]); };
        for (const g of grupos) {
            const meio = tipo === 'email' ? 'e-mail' : 'WhatsApp';
            if (!String(g.DESTINO).trim()) {
                registrar((tipo === 'email' ? 'Nenhum e-mail especificado' : 'Nenhum número WhatsApp (Fone 01) especificado') + ' no cadastro do cliente ' + g.CLI_CODIGO + ' - ' + g.CLI_NOME + '.');
                continue;
            }
            registrar('Enviando ' + meio + ' com o(s) boleto(s) ' + g.BOLETOS + ' para ' + g.CLI_NOME + '...');
            try {
                const msg = tipo === 'email'
                    ? await chamar('firenet/boletos', 'emailselecao', { CLIENTE: g.CLI_CODIGO, CODIGOS: g.BOLETOS, DESTINATARIOS: g.DESTINO })
                    : await chamar('firenet/whatsapp', 'enviarboletos', { CLIENTE: g.CLI_CODIGO, CODIGOS: g.BOLETOS, NUMERO: g.DESTINO });
                registrar('   ' + msg);
            } catch (error) {
                const dados = error?.data ?? error?.response?.data;
                if (dados?.token === 'expirado') { logout(); return; }
                registrar('   Erro: ' + (dados?.msg ?? error?.message ?? 'falha no envio.'));
            }
        }
        registrar('Processo terminado...');
        setProcessando(false);
    }


    function fecharLoc(data, mapa) {
        selecionar(data, setFiltros, mapa);
        setShowLoc('');
    }

    function fechar() {
        if (processando) return;
        setDisponiveis([]);
        setSelecionados([]);
        setLog([]);
        setConfirmacao(null);
        onCloseModal();
    }

    const colunas = [
        <PettColumn key="c" field="BOL_CODIGO" header="Boleto" align="right" alignHeader="right"></PettColumn>,
        <PettColumn key="v" field="BOL_DTVENCIMENTO" header="Vencimento" body={(r) => formatarDataStr2(r, 'BOL_DTVENCIMENTO')} align="center" alignHeader="center"></PettColumn>,
        <PettColumn key="n" field="BOL_NOME" header="Cliente"></PettColumn>,
        <PettColumn key="t" field="BOL_VALORTOTAL" header="Valor" body={(r) => formatarMoeda(r, 'BOL_VALORTOTAL')} align="right" alignHeader="right"></PettColumn>,
        <PettColumn key="s" field="BOL_STATUS" header="Status" body={(r) => nomeStatus[r.BOL_STATUS] ?? r.BOL_STATUS} align="center" alignHeader="center"></PettColumn>,
        <PettColumn key="b" field="CON_BANCO" header="Banco" align="center" alignHeader="center"></PettColumn>,
    ];

    return <>
        <PettModal show={showModal} title="Selecionar Boletos" fullscreen fechar={false}>
            <div className="row g-1 mb-1">
                <PettFieldDrop size="col-lg-2 col-md-4 col-6" label="DATA" name="DATA" value={filtros.DATA} set={setFiltros} options={selectData}/>
                <PettFieldDate size="col-lg-2 col-md-4 col-6" label="DATA INICIAL" name="DATAINICIAL" value={filtros.DATAINICIAL} set={setFiltros}/>
                <PettFieldDate size="col-lg-2 col-md-4 col-6" label="DATA FINAL" name="DATAFINAL" value={filtros.DATAFINAL} set={setFiltros}/>
                <PettFieldDrop size="col-lg-2 col-md-4 col-6" label="STATUS" name="STATUS" value={filtros.STATUS} set={setFiltros} options={selectStatus}/>
                <PettFieldText size="col-lg-2 col-md-4 col-6" label="CÓDIGO" name="BOL_CODIGO" value={filtros.BOL_CODIGO} set={setFiltros} keyfilter="int"/>
            </div>
            <div className="row g-1 mb-2">
                <PettFieldLoc size="col-lg-1 col-md-2 col-4" label="CONTA" name="BOL_CONTA" value={filtros.BOL_CONTA} set={setFiltros} keyfilter="int" onClick={() => setShowLoc('conta')} onBlur={(e) => localizar(CONTAS, e.target.value, setFiltros, mapaConta)}/>
                <PettFieldText size="col-lg-4 col-md-4 col-8" label="NOME CONTA" name="CON_NOME" value={filtros.CON_NOME} readOnly disabled/>
                <PettFieldLoc size="col-lg-1 col-md-2 col-4" label="CLIENTE" name="BOL_CLIENTE" value={filtros.BOL_CLIENTE} set={setFiltros} keyfilter="int" onClick={() => setShowLoc('cliente')} onBlur={(e) => localizar(CLIENTES, e.target.value, setFiltros, mapaCliente)}/>
                <PettFieldText size="col-lg-4 col-md-4 col-8" label="NOME CLIENTE" name="CLI_NOME" value={filtros.CLI_NOME} readOnly disabled/>
                <div className="col-lg-2 col-12 d-flex align-items-end gap-1">
                    <PettButton caption="Filtrar" icone="search" click={filtrar} disabled={processando}/>
                    <PettButton caption="Limpar" icone="reset" click={() => setFiltros(filtrosIniciais())} disabled={processando}/>
                </div>
            </div>

            <PettIf condicional={!confirmacao}>
                <div className="row g-2">
                    <div className="col-lg-6">
                        <div className="d-flex align-items-center gap-2 mb-1">
                            <strong>Boletos ({disponiveis.length})</strong>
                            <div className="ms-auto"><PettButton caption="Selecionar todos" icone="plus" size="sm" click={selecionarTodos} disabled={processando || disponiveis.length === 0}/></div>
                        </div>
                        <div style={{ maxHeight: '45vh', overflow: 'auto' }}>
                            <PettGrid listagem={disponiveis} rowSelect={(linha) => { if (!processando) selecionarUm(linha); }}>{colunas}</PettGrid>
                        </div>
                    </div>
                    <div className="col-lg-6">
                        <div className="d-flex align-items-center gap-2 mb-1">
                            <strong>Selecionados ({selecionados.length}) · {formatarMoedaStr(totalSelecionado)}</strong>
                            <div className="ms-auto"><PettButton caption="Remover todos" icone="minus" size="sm" click={removerTodos} disabled={processando || selecionados.length === 0}/></div>
                        </div>
                        <div style={{ maxHeight: '45vh', overflow: 'auto' }}>
                            <PettGrid listagem={selecionados} rowSelect={(linha) => { if (!processando) removerUm(linha); }}>{colunas}</PettGrid>
                        </div>
                    </div>
                </div>
                <div className="small mt-1">Clique num boleto para passá-lo de uma grade para a outra.</div>
            </PettIf>

            <PettIf condicional={!!confirmacao}>
                <div className="fw-bold mb-1">Confirme {confirmacao?.tipo === 'email' ? 'os e-mails' : 'os números de WhatsApp'} de cada cliente</div>
                {(confirmacao?.grupos ?? []).map((g, i) => (
                    <div className="row g-1 mb-1" key={g.CLI_CODIGO}>
                        <PettFieldText size="col-lg-5 col-12" label={'CLIENTE · BOLETOS ' + g.BOLETOS} name={'C' + i} value={g.CLI_CODIGO + ' - ' + g.CLI_NOME} readOnly disabled/>
                        <PettFieldText size="col-lg-7 col-12" label={confirmacao?.tipo === 'email' ? 'E-MAILS (SEPARADOS POR VÍRGULA)' : 'NÚMERO WHATSAPP'} name={'D' + i}
                            value={destinos['D' + i] ?? ''} set={setDestinos}/>
                    </div>
                ))}
                <div className="d-flex gap-1 mt-2">
                    <PettButton caption="Enviar" icone="paper_plane" click={() => enviarGrupos(confirmacao.tipo, confirmacao.grupos.map((g, i) => ({ ...g, DESTINO: destinos['D' + i] ?? '' })))}/>
                    <PettButton caption="Voltar" icone="undo" click={() => setConfirmacao(null)}/>
                </div>
            </PettIf>

            <PettIf condicional={log.length > 0}>
                <div className="fw-bold mt-3 mb-1">Mensagens</div>
                <div className="border rounded p-2 small font-monospace" style={{ whiteSpace: 'pre-wrap', maxHeight: '25vh', overflow: 'auto', borderColor: 'var(--pett-color-border)' }}>
                    {log.join('\n')}
                </div>
            </PettIf>

            <PettModal.Footer>
                <div className="w-100 d-flex flex-wrap align-items-center gap-1">
                    <PettButton caption="Imprimir" icone="print" click={imprimirSelecionados} disabled={processando}/>
                    <PettButton caption="Enviar E-mail" icone="paper_plane" click={() => iniciarEnvio('email')} disabled={processando}/>
                    <PettButton caption="Enviar WhatsApp" icone="paper_plane" click={() => iniciarEnvio('whatsapp')} disabled={processando}/>
                    <PettFieldCheck size="col-auto ms-2" label="Confirmar os destinatários antes de enviar" name="CONFIRMAR" value={!!opcoesEnvio.CONFIRMAR} set={setOpcoesEnvio} disabled={processando}/>
                    <div className="ms-auto"><PettButton caption="Fechar" icone="cancel" click={fechar} disabled={processando}/></div>
                </div>
            </PettModal.Footer>
        </PettModal>

        <ContasLoc   showModal={showLoc === 'conta'}   onCloseModal={(data) => fecharLoc(data, mapaConta)}/>
        <ClientesLoc showModal={showLoc === 'cliente'} onCloseModal={(data) => fecharLoc(data, mapaCliente)}/>
    </>
}

export default BoletosSelecionar;
