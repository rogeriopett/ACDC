//Atualizacoes:
//2026.12.14 - Criado: contingencias da NFC-e (port do FormNfceContingencias do Firenet; ops de firenet/nfces): abas Pendentes (consultar
//             na SEFAZ), Off-line (transmitir), A Inutilizar e Abertas (inutilizar os numeros), Resultados e Logs. Liga/desliga a
//             contingencia off-line (op contingencia do caixa) e consulta o status do servico.
import { useContext, useEffect, useState } from 'react';
import { useNavigate } from 'react-router-dom';

import { PettAlert } from 'pett-componentes';
import { PettBadge } from 'pett-componentes';
import { PettButton } from 'pett-componentes';
import { PettColumn } from 'pett-componentes';
import { PettFieldDate } from 'pett-componentes';
import { PettFieldText } from 'pett-componentes';
import { PettGrid } from 'pett-componentes';
import { PettIf } from 'pett-componentes';
import { PettMensagem } from 'pett-componentes';
import { PettModal } from 'pett-componentes';
import { PettSwitch } from 'pett-componentes';
import { PettTab } from 'pett-componentes';
import { PettTabPanel } from 'pett-componentes';

import Api from '../../Api';
import { AuthContext } from '../../Contextos/Auth';
import BarraOpcoes from '../../Componentes/BarraOpcoes';
import BarraSuperior from '../../Componentes/BarraSuperior';
import ColunaCentral from '../../Componentes/ColunaCentral';
import Rodape from '../../Componentes/Rodape';
import { formatarDataFb, formatarDataStr, formatarDataStr2, formatarMoeda, tratarCatch } from '../../Funcoes';

const ENDPOINT = 'firenet/nfces';

// abas das notas: lista do Phill (op contingencias), op da acao e textos.
const ABAS = [
    { chave: 'PENDENTES',  titulo: 'Pendentes',   op: 'consultarpendentes', botao: 'Consultar na SEFAZ', icone: 'search',
      ajuda: 'NFC-e enviadas sem resposta da SEFAZ. A consulta resolve cada uma: autorizada e substituída pela emitida off-line é cancelada por substituição (transmita a off-line antes); autorizada sem substituta recebe o protocolo e lança estoque e financeiro; não recebida pela SEFAZ tem o número inutilizado.' },
    { chave: 'OFFLINE',    titulo: 'Off-line',    op: 'transmitiroffline',  botao: 'Transmitir',         icone: 'paper_plane',
      ajuda: 'NFC-e emitidas em contingência off-line, ainda não transmitidas. Estoque e financeiro já foram lançados na emissão. A SEFAZ deve recebê-las em até 24 horas.' },
    { chave: 'INUTILIZAR', titulo: 'A Inutilizar', op: 'inutilizarnumeros', botao: 'Inutilizar na SEFAZ', icone: 'cancel',
      ajuda: 'Cupons cancelados antes do envio: o número precisa ser inutilizado na SEFAZ.' },
    { chave: 'ABERTAS',    titulo: 'Abertas',     op: 'inutilizarnumeros',  botao: 'Inutilizar na SEFAZ', icone: 'cancel',
      ajuda: 'NFC-e em aberto que nunca foram enviadas. Atenção: o cupom em andamento num caixa também aparece aqui. Inutilizar o número encerra o cupom; se ele veio de um pedido (DAV), o pedido volta para aberto.' },
];

const hoje = () => formatarDataFb(new Date());

function NfcesContingencias() {
    const { logout, empresaSelecionada } = useContext(AuthContext);
    const navigate = useNavigate();
    const [ dados, setDados ] = useState({});              // op contingencias
    const [ carregando, setCarregando ] = useState(false);
    const [ processando, setProcessando ] = useState(false);
    const [ aba, setAba ] = useState(0);
    const [ marcados, setMarcados ] = useState([]);
    const [ resultados, setResultados ] = useState([]);
    const [ log, setLog ] = useState('');
    const [ filtroLogs, setFiltroLogs ] = useState({ DATAINICIAL: hoje(), DATAFINAL: hoje(), NFC_CODIGO: '' });
    const [ logs, setLogs ] = useState([]);
    const [ texto, setTexto ] = useState(null);            // { titulo, texto } da janela de texto

    const ABA_RESULTADOS = ABAS.length;
    const abaNotas = aba < ABAS.length ? ABAS[aba] : null;
    const notas = abaNotas ? (dados[abaNotas.chave] || []) : [];
    const online = dados.ONLINE !== 'N';

    function novoFormData(op) {
        const formData = new FormData();
        formData.set('op', op);
        formData.set('empresa', empresaSelecionada.value);
        return formData;
    }

    async function carregar() {
        setCarregando(true);
        try {
            const response = await Api.post(ENDPOINT, novoFormData('contingencias'));
            if (response.data.erro === 'S') throw response;
            setDados(response.data.msg || {});
        } catch (error) {
            tratarCatch('NfcesContingencias contingencias', error, logout);
        } finally {
            setCarregando(false);
        }
    }

    useEffect(() => {
        carregar();
        //eslint-disable-next-line
    },[empresaSelecionada.value]);

    // a selecao vale para a aba aberta.
    function trocarAba(indice) {
        setAba(indice);
        setMarcados([]);
    }

    function marcar(codigo, valor) {
        setMarcados(prev => valor ? [...prev.filter(c => c !== codigo), codigo] : prev.filter(c => c !== codigo));
    }

    const marcarTodos = () => setMarcados(notas.map(n => n.NFC_CODIGO));
    const inverter = () => setMarcados(notas.filter(n => !marcados.includes(n.NFC_CODIGO)).map(n => n.NFC_CODIGO));

    async function processar() {
        if (!abaNotas) return;
        if (marcados.length === 0) { PettMensagem.aviso('Ooops!', 'Nenhuma NFC-e selecionada.'); return; }
        const confirmou = await PettMensagem.confirmar(abaNotas.botao + '?', 'Você tem ' + marcados.length + ' NFC-e selecionada(s). ' + abaNotas.ajuda);
        if (!confirmou) return;
        const formData = novoFormData(abaNotas.op);
        formData.set('CODIGOS', marcados.join(','));
        setProcessando(true);
        PettMensagem.carregando('Processando...', 'Comunicando com a SEFAZ...');
        try {
            const response = await Api.post(ENDPOINT, formData);
            if (response.data.erro === 'S') throw response;
            PettMensagem.fechar();
            const r = response.data.msg || {};
            setResultados(r.RESULTADOS || []);
            setLog(r.LOG || '');
            setMarcados([]);
            setAba(ABA_RESULTADOS);
            const erros = (r.RESULTADOS || []).filter(x => x.OK !== 'S').length;
            if (erros > 0) PettMensagem.aviso('Processo concluído', erros + ' NFC-e não foram processadas. Veja a mensagem de cada uma na aba Resultados.');
            else PettMensagem.sucesso('Processo concluído', 'Veja o resultado de cada NFC-e na aba Resultados.');
            carregar();
        } catch (error) {
            PettMensagem.fechar();
            tratarCatch('NfcesContingencias ' + abaNotas.op, error, logout);
        } finally {
            setProcessando(false);
        }
    }

    // LigarDesligarContingencia1Click (op contingencia do caixa).
    async function alternarContingencia() {
        const ligar = online;
        const confirmou = await PettMensagem.confirmar(ligar ? 'Ligar a contingência off-line?' : 'Desligar a contingência off-line?', ligar
            ? 'Os caixas passam a emitir a NFC-e off-line (sem enviar para a SEFAZ). Use quando a SEFAZ estiver fora do ar.'
            : 'Os caixas voltam a enviar a NFC-e para a SEFAZ. Depois, transmita as notas emitidas off-line (aba Off-line).');
        if (!confirmou) return;
        const formData = novoFormData('contingencia');
        formData.set('LIGAR', ligar ? 'S' : 'N');
        try {
            const response = await Api.post('firenet/caixanfce', formData);
            if (response.data.erro === 'S') throw response;
            carregar();
        } catch (error) {
            tratarCatch('NfcesContingencias contingencia', error, logout);
        }
    }

    async function statusServico() {
        PettMensagem.carregando('Processando...', 'Consultando o status do serviço na SEFAZ...');
        try {
            const response = await Api.post(ENDPOINT, novoFormData('statusservico'));
            PettMensagem.fechar();
            if (response.data.erro === 'S') throw response;
            setTexto({ titulo: 'Status do serviço da NFC-e', texto: response.data.msg?.LOG ?? '' });
        } catch (error) {
            PettMensagem.fechar();
            tratarCatch('NfcesContingencias statusservico', error, logout);
        }
    }

    // PngBitBtn9Click: logs do periodo.
    async function pesquisarLogs() {
        const formData = novoFormData('logs');
        formData.set('DATAINICIAL', formatarDataFb(filtroLogs.DATAINICIAL));
        formData.set('DATAFINAL', formatarDataFb(filtroLogs.DATAFINAL));
        formData.set('NFC_CODIGO', filtroLogs.NFC_CODIGO ?? '');
        setCarregando(true);
        try {
            const response = await Api.post(ENDPOINT, formData);
            if (response.data.erro === 'S') throw response;
            setLogs(response.data.msg || []);
        } catch (error) {
            tratarCatch('NfcesContingencias logs', error, logout);
        } finally {
            setCarregando(false);
        }
    }

    // o clique no switch nao chega na linha.
    const bodyMarcar = (r) => (
        <div className="d-flex justify-content-center" onClick={(e) => e.stopPropagation()}>
            <PettSwitch checked={marcados.includes(r.NFC_CODIGO)} onChange={(e) => marcar(r.NFC_CODIGO, e.value === true)}/>
        </div>
    );

    const abrirNota = (r) => navigate('/nfces/' + r.NFC_CODIGO);

    const gradeNotas = (chave) => (
        <PettGrid listagem={dados[chave] || []} rowSelect={abrirNota} scrollHeight="50vh" emptyMessage={carregando ? 'Pesquisando...' : 'Nenhuma NFC-e.'}>
            <PettColumn header="" body={bodyMarcar} align="center" width={45} resizable={false}></PettColumn>
            <PettColumn field="NFC_CODIGO" header="Número" sortable></PettColumn>
            <PettColumn field="NFC_DTEMISSAO" header="Emissão" body={(r) => formatarDataStr2(r, 'NFC_DTEMISSAO')} sortable></PettColumn>
            <PettColumn field="NFC_HRCADASTRO" header="Hora"></PettColumn>
            <PettColumn field="NFC_NOME" header="Consumidor" sortable></PettColumn>
            <PettColumn field="NFC_VALORTOTAL" header="Valor Total" body={(r) => formatarMoeda(r, 'NFC_VALORTOTAL')} align="right" alignHeader="right"></PettColumn>
            <PettColumn field="NFC_CODIGONFCE" header="Original" align="center" alignHeader="center"></PettColumn>
            <PettColumn field="NFC_VENDA" header="Pedido" align="center" alignHeader="center"></PettColumn>
            <PettColumn field="NFC_MOTIVOINUTILIZACAO" header="Motivo"></PettColumn>
            <PettColumn field="NFC_USUARIO" header="Usuário"></PettColumn>
        </PettGrid>
    );

    const contador = (chave) => (dados[chave] || []).length;

    return <>
        <BarraSuperior />
        <BarraOpcoes titulo="Contingências da NFC-e" linkBack="/nfces">
            <PettButton caption="Atualizar" icone="reset" click={carregar} disabled={carregando || processando}/>
            <PettButton caption={online ? 'Ligar Contingência' : 'Desligar Contingência'} icone={online ? 'flash_red' : 'flash_green'} click={alternarContingencia} disabled={processando}/>
            <PettButton caption="Status do Serviço" icone="nfe" click={statusServico} disabled={processando}/>
        </BarraOpcoes>

        <ColunaCentral left="false" right="false" className="container-fluid pt-3">
            <PettIf condicional={!online}>
                <PettAlert variant="red" titulo="Contingência off-line ligada" className="mb-3">
                    Desde {dados.CONTINGENCIADESDE}.{dados.CONTINGENCIAJUST ? ' Motivo: ' + dados.CONTINGENCIAJUST + '.' : ''} Quando a SEFAZ voltar,
                    desligue a contingência e transmita as notas da aba Off-line.
                </PettAlert>
            </PettIf>
            <PettIf condicional={online && contador('OFFLINE') > 0}>
                <PettAlert variant="orange" className="mb-3">
                    Há {contador('OFFLINE')} NFC-e emitida(s) off-line esperando a transmissão (aba Off-line).
                </PettAlert>
            </PettIf>

            <PettTab className="mb-5" activeIndex={aba} onTabChange={trocarAba}>
                {ABAS.map((a) => (
                    <PettTabPanel key={a.chave} header={a.titulo + ' (' + contador(a.chave) + ')'}>
                        <div className="small mb-2">{a.ajuda} Clique na linha para abrir a NFC-e.</div>
                        <div className="d-flex flex-wrap gap-1 mb-2">
                            <PettButton caption={a.botao} icone={a.icone} click={processar} disabled={processando || marcados.length === 0}/>
                            <PettButton caption="Marcar Todas" icone="checkmark" click={marcarTodos} disabled={contador(a.chave) === 0}/>
                            <PettButton caption="Inverter" icone="reset" click={inverter} disabled={contador(a.chave) === 0}/>
                            <span className="align-self-center ms-2">{marcados.length} de {contador(a.chave)} selecionada(s)</span>
                        </div>
                        {gradeNotas(a.chave)}
                    </PettTabPanel>
                ))}

                <PettTabPanel header={'Resultados (' + resultados.length + ')'}>
                    <PettGrid listagem={resultados} scrollHeight="40vh" emptyMessage="Nenhum processo executado." rowSelect={(r) => navigate('/nfces/' + r.NFC_CODIGO)}>
                        <PettColumn field="NFC_CODIGO" header="NFC-e" sortable></PettColumn>
                        <PettColumn field="OK" header="Situação" body={(r) => <PettBadge variant={r.OK === 'S' ? 'green' : 'red'} contador={false}>{r.OK === 'S' ? 'OK' : 'ERRO'}</PettBadge>} align="center" alignHeader="center"></PettColumn>
                        <PettColumn field="MENSAGEM" header="Mensagem"></PettColumn>
                    </PettGrid>
                    <pre className="small p-2 border rounded mt-3" style={{ maxHeight: '40vh', overflow: 'auto', whiteSpace: 'pre-wrap', wordBreak: 'break-all' }}>{log || 'Nenhum processo executado.'}</pre>
                </PettTabPanel>

                <PettTabPanel header="Logs">
                    <div className="row g-1 mb-1">
                        <PettFieldDate size="col-xl-2 col-lg-2 col-md-3 col-sm-4" label="DE" name="DATAINICIAL" value={filtroLogs.DATAINICIAL} set={setFiltroLogs}/>
                        <PettFieldDate size="col-xl-2 col-lg-2 col-md-3 col-sm-4" label="ATÉ" name="DATAFINAL" value={filtroLogs.DATAFINAL} set={setFiltroLogs}/>
                        <PettFieldText size="col-xl-1 col-lg-2 col-md-3 col-sm-4" label="NFC-E" name="NFC_CODIGO" value={filtroLogs.NFC_CODIGO} set={setFiltroLogs} keyfilter="int"/>
                    </div>
                    <div className="d-flex gap-1 mb-2">
                        <PettButton caption="Pesquisar" icone="search" click={pesquisarLogs} disabled={carregando}/>
                    </div>
                    <PettGrid listagem={logs} scrollHeight="50vh" emptyMessage="Nenhum log no período (no máximo 1000)."
                        rowSelect={(l) => setTexto({ titulo: 'NFC-e ' + l.NCL_NFCE + ' - ' + l.NCL_NOME + ' - ' + formatarDataStr(l.NCL_DATA) + ' ' + (l.NCL_HORA ?? ''), texto: l.NCL_DESCRICAO })}>
                        <PettColumn field="NCL_DATA" header="Data" body={(r) => formatarDataStr2(r, 'NCL_DATA')}></PettColumn>
                        <PettColumn field="NCL_HORA" header="Hora"></PettColumn>
                        <PettColumn field="NCL_NFCE" header="NFC-e"></PettColumn>
                        <PettColumn field="NCL_NOME" header="Operação"></PettColumn>
                        <PettColumn field="NCL_USUARIO" header="Usuário"></PettColumn>
                        <PettColumn field="NCL_DESCRICAO" header="Descrição" body={(r) => String(r.NCL_DESCRICAO ?? '').slice(0, 100)}></PettColumn>
                    </PettGrid>
                </PettTabPanel>
            </PettTab>
        </ColunaCentral>
        <Rodape />

        <PettModal show={!!texto} title={texto?.titulo ?? ''} fechar={false} size="lg">
            <div className="font-monospace small" style={{ whiteSpace: 'pre-wrap', maxHeight: '60vh', overflow: 'auto' }}>{texto?.texto}</div>
            <PettModal.Footer>
                <div className="w-100 d-flex justify-content-end">
                    <PettButton caption="Fechar" icone="cancel" click={() => setTexto(null)}/>
                </div>
            </PettModal.Footer>
        </PettModal>
    </>
}

export default NfcesContingencias;
