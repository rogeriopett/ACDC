//Atualizacoes:
//2026.12.07 - Criado: cartas de correcao da NF-e (FormNfeCCe do Firenet, rota firenet/nfecce): incluir, alterar e excluir (so a
//             carta ainda nao protocolada), enviar para a SEFAZ, imprimir as protocoladas e enviar por e-mail (EmailsEnviar com o
//             PDF e o XML da carta anexados).
//2026.12.17 - Badges do Bootstrap (span com className="badge") trocados pelo PettBadge.
import { useContext, useEffect, useState } from 'react';

import { PettBadge } from 'pett-componentes';
import { PettButton } from 'pett-componentes';
import { PettColumn } from 'pett-componentes';
import { PettFieldTextArea } from 'pett-componentes';
import { PettGrid } from 'pett-componentes';
import { PettIf } from 'pett-componentes';
import { PettMensagem } from 'pett-componentes';
import { PettModal } from 'pett-componentes';

import Api from '../../Api';
import { AuthContext } from '../../Contextos/Auth';
import EmailsEnviar from './EmailsEnviar';
import { base64ParaBytes, formatarDataStr2, formatarHora, pdfViewer, tratarCatch } from '../../Funcoes';

const ENDPOINT = 'firenet/nfecce';
const TEXTO_MINIMO = 15;
const TEXTO_MAXIMO = 1000;

// props: showModal, onCloseModal(alterou), nfe (NFE_CODIGO). O Nfes.jsx so abre com a NF-e finalizada (como no Firenet).
function NfesCCe(props) {
    const { showModal, onCloseModal, nfe } = props;
    const { logout, empresaSelecionada } = useContext(AuthContext);
    const [ cartas, setCartas ] = useState([]);
    const [ carregando, setCarregando ] = useState(false);
    const [ selecionada, setSelecionada ] = useState(null);  // carta clicada na lista
    const [ edicao, setEdicao ] = useState(null);            // { NCC_CODIGO, NCC_TEXTO } com o formulario aberto
    const [ alterou, setAlterou ] = useState(false);         // o Nfes.jsx recarrega a nota (NFE_TOTALCCE)
    const [ envioEmail, setEnvioEmail ] = useState(null);    // { inicial, anexos }

    async function chamar(op, campos = {}) {
        const formData = new FormData();
        formData.set('op', op);
        formData.set('empresa', empresaSelecionada.value);
        for (const campo in campos) formData.set(campo, campos[campo] ?? '');
        const response = await Api.post(ENDPOINT, formData);
        if (response.data.erro === 'S') throw response;
        return response.data.msg;
    }

    // lista as cartas da nota; manter = NCC_CODIGO que continua selecionado.
    async function listar(manter) {
        setCarregando(true);
        try {
            const lista = (await chamar('listar', { NFE_CODIGO: nfe.NFE_CODIGO })) ?? [];
            setCartas(lista);
            setSelecionada(lista.find(c => c.NCC_CODIGO === manter) ?? null);
        } catch (error) {
            tratarCatch('NfesCCe listar', error, logout);
        }
        setCarregando(false);
    }

    useEffect(() => {
        if (!showModal || !nfe?.NFE_CODIGO) return;
        setCartas([]);
        setSelecionada(null);
        setEdicao(null);
        setAlterou(false);
        listar();
        //eslint-disable-next-line
    }, [showModal, nfe?.NFE_CODIGO]);

    // chama a op com a mensagem de espera; erro vai para o tratarCatch e devolve null.
    async function executar(espera, op, campos) {
        PettMensagem.carregando('Processando...', espera);
        try {
            const r = await chamar(op, campos);
            PettMensagem.fechar();
            return r ?? true;
        } catch (error) {
            PettMensagem.fechar();
            tratarCatch('NfesCCe ' + op, error, logout);
            return null;
        }
    }

    async function gravar() {
        const texto = String(edicao.NCC_TEXTO ?? '').replace(/\s+/g, ' ').trim();
        if (texto.length < TEXTO_MINIMO) { PettMensagem.aviso('Ooops!', 'O texto da correção deve ter no mínimo ' + TEXTO_MINIMO + ' caracteres.'); return; }
        const op = edicao.NCC_CODIGO ? 'atualizar' : 'inserir';
        const r = await executar('Gravando a carta de correção...', op, { NCC_CODIGO: edicao.NCC_CODIGO, NCC_NFE: nfe.NFE_CODIGO, NCC_TEXTO: texto });
        if (!r) return;
        setEdicao(null);
        setAlterou(true);
        listar(r.NCC_CODIGO);
    }

    async function excluir() {
        const confirmou = await PettMensagem.confirmar('Excluir a carta de correção?', 'A carta de correção ' + selecionada.NCC_SEQUENCIAL + ' será excluída.');
        if (!confirmou) return;
        const r = await executar('Excluindo a carta de correção...', 'excluir', { NCC_CODIGO: selecionada.NCC_CODIGO });
        if (!r) return;
        setAlterou(true);
        listar();
    }

    async function enviar() {
        const confirmou = await PettMensagem.confirmar('Enviar a carta de correção?', 'A carta de correção ' + selecionada.NCC_SEQUENCIAL + ' será enviada para a SEFAZ. Depois de protocolada, ela não pode mais ser alterada nem excluída.');
        if (!confirmou) return;
        const r = await executar('Enviando a carta de correção para a SEFAZ...', 'enviar', { NCC_CODIGO: selecionada.NCC_CODIGO });
        if (!r) return;
        setAlterou(true);
        PettMensagem.sucesso('Carta de correção registrada', 'Protocolo: ' + r.PROTOCOLO + ' - ' + r.PROTOCOLODH);
        listar(selecionada.NCC_CODIGO);
    }

    async function imprimir() {
        const r = await executar('Gerando o PDF das cartas de correção...', 'imprimir', { NFE_CODIGO: nfe.NFE_CODIGO });
        if (r) pdfViewer(r);
    }

    // GerarEmail do Firenet: o Phill devolve os campos do e-mail preenchidos, o PDF e o XML da carta.
    async function email() {
        const r = await executar('Preparando o e-mail...', 'email', { NCC_CODIGO: selecionada.NCC_CODIGO });
        if (!r) return;
        const pdf = new File([base64ParaBytes(r.PDF)], r.NOMEPDF, { type: 'application/pdf' });
        const xml = new File([base64ParaBytes(r.XML)], r.NOMEXML, { type: 'application/xml' });
        setEnvioEmail({ inicial: r.EMAIL, anexos: [pdf, xml] });
    }

    const protocolada = !!selecionada?.NCC_PROTOCOLO;
    const podeAlterar = !!selecionada && !protocolada;
    const temProtocolada = cartas.some(c => !!c.NCC_PROTOCOLO);
    const tamanho = String(edicao?.NCC_TEXTO ?? '').length;

    return <>
        <PettModal show={showModal} title={'Cartas de correção da NF-e ' + (nfe?.NFE_CODIGO ?? '')} fechar={false} size="lg">
            <PettIf condicional={!edicao}>
                <div className="d-flex flex-wrap gap-1 mb-2">
                    <PettButton caption="Nova" icone="plus" click={() => setEdicao({ NCC_CODIGO: '', NCC_TEXTO: '' })}/>
                    <PettButton caption="Editar" icone="pencil" click={() => setEdicao({ NCC_CODIGO: selecionada.NCC_CODIGO, NCC_TEXTO: selecionada.NCC_TEXTO })} condicional={podeAlterar}/>
                    <PettButton caption="Excluir" icone="minus" click={excluir} condicional={podeAlterar}/>
                    <PettButton caption="Enviar para a SEFAZ" icone="paper_plane" click={enviar} condicional={podeAlterar}/>
                    <PettButton caption="Enviar por e-mail" icone="send" click={email} condicional={protocolada}/>
                    <PettButton caption="Imprimir" icone="print" click={imprimir} condicional={temProtocolada}/>
                </div>

                <PettIf condicional={!carregando && cartas.length === 0}>
                    <div className="p-3 text-center">Nenhuma carta de correção nesta NF-e.</div>
                </PettIf>
                <PettIf condicional={cartas.length > 0}>
                    <PettGrid listagem={cartas} rowSelect={(row) => setSelecionada(row)}>
                        <PettColumn field="NCC_SEQUENCIAL" header="Seq." align="center" alignHeader="center"></PettColumn>
                        <PettColumn field="NCC_DATA" header="Data" body={(row) => formatarDataStr2(row, 'NCC_DATA') + ' ' + formatarHora(row.NCC_HORA)} align="center" alignHeader="center"></PettColumn>
                        <PettColumn field="NCC_TEXTO" header="Correção"></PettColumn>
                        <PettColumn field="NCC_PROTOCOLO" header="Protocolo" body={(row) => row.NCC_PROTOCOLO ? row.NCC_PROTOCOLO : <PettBadge variant="yellow">NÃO ENVIADA</PettBadge>} align="center" alignHeader="center"></PettColumn>
                        <PettColumn field="NCC_PROTOCOLODH" header="Data/hora protocolo"></PettColumn>
                    </PettGrid>
                </PettIf>
                <PettIf condicional={!!selecionada}>
                    <div className="small mt-2">Selecionada: carta {selecionada?.NCC_SEQUENCIAL}{protocolada ? ' (protocolada: não pode mais ser alterada nem excluída)' : ' (ainda não enviada)'}.</div>
                </PettIf>
            </PettIf>

            <PettIf condicional={!!edicao}>
                <div className="row g-1 mb-1">
                    <PettFieldTextArea size="col-12" label="CORREÇÃO" name="NCC_TEXTO" value={edicao?.NCC_TEXTO ?? ''} set={setEdicao} rows={6} maxLength={TEXTO_MAXIMO}/>
                </div>
                <div className="small">
                    {tamanho} de {TEXTO_MAXIMO} caracteres (mínimo {TEXTO_MINIMO}). A carta de correção não pode corrigir valores, impostos, quantidades,
                    o remetente ou o destinatário (CNPJ, CPF, razão social), nem a data de emissão ou de saída.
                </div>
            </PettIf>

            <PettModal.Footer>
                <div className="w-100 d-flex justify-content-end gap-1">
                    <PettButton caption="Gravar" icone="checkmark" click={gravar} condicional={!!edicao}/>
                    <PettButton caption="Cancelar" icone="cancel" click={() => setEdicao(null)} condicional={!!edicao}/>
                    <PettButton caption="Fechar" icone="cancel" click={() => onCloseModal(alterou)} condicional={!edicao}/>
                </div>
            </PettModal.Footer>
        </PettModal>

        <PettIf condicional={!!envioEmail}>
            <EmailsEnviar showModal={!!envioEmail} inicial={envioEmail?.inicial} anexosFixos={envioEmail?.anexos ?? []}
                onCloseModal={() => setEnvioEmail(null)}/>
        </PettIf>
    </>
}

export default NfesCCe;
