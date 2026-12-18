//Atualizacoes:
//2026.12.18 - Criado a partir do FormSegurosAnexos do Firenet (ops anexos, anexo, inseriranexo, excluiranexo e emailanexo de
//             firenet/seguros): adicionar (PettUpload), baixar, eliminar e enviar um anexo por e-mail (EmailsEnviar).
//2026.12.18 - Opcoes da linha com icones clicaveis (Link + PettIcon), como nas outras grades, no lugar dos PettButton.
import { useContext, useEffect, useState } from 'react';
import { Link } from 'react-router-dom';

import { PettButton } from 'pett-componentes';
import { PettColumn } from 'pett-componentes';
import { PettGrid } from 'pett-componentes';
import { PettIcon } from 'pett-componentes';
import { PettMensagem } from 'pett-componentes';
import { PettModal } from 'pett-componentes';
import { PettUpload } from 'pett-componentes';

import Api from '../../Api';
import { AuthContext } from '../../Contextos/Auth';
import EmailsEnviar from './EmailsEnviar';
import { base64ParaBytes, baixarBase64, tratarCatch } from '../../Funcoes';

const TAMANHO_MAXIMO = 20 * 1024 * 1024; // o mesmo limite do Phill.

const formatarTamanho = (bytes) => {
    const n = Number(bytes) || 0;
    if (n >= 1024 * 1024) return (n / 1024 / 1024).toFixed(1).replace('.', ',') + ' MB';
    if (n >= 1024) return Math.ceil(n / 1024) + ' KB';
    return n + ' bytes';
};

const formatarDataHora = (texto) => {
    const [data, hora] = (texto ?? '').split(' ');
    const [ano, mes, dia] = (data ?? '').split('-');
    return dia ? `${dia}/${mes}/${ano} ${hora ?? ''}` : '';
};

function SegurosAnexos(props) {
    const { seguro, showModal, onCloseModal } = props;
    const { logout, empresaSelecionada } = useContext(AuthContext);
    const [ anexos, setAnexos ] = useState([]);
    const [ carregando, setCarregando ] = useState(false);
    const [ chaveUpload, setChaveUpload ] = useState(0);
    const [ envioEmail, setEnvioEmail ] = useState(null);

    useEffect(() => {
        if (showModal && seguro?.SEG_CODIGO) listar();
        //eslint-disable-next-line
    }, [showModal]);

    function dadosBase(op, campos = {}) {
        const formData = new FormData();
        formData.set('op', op);
        formData.set('empresa', empresaSelecionada.value);
        formData.set('SEG_CODIGO', seguro.SEG_CODIGO);
        Object.keys(campos).forEach((key) => formData.set(key, campos[key] ?? ''));
        return formData;
    }

    async function chamar(op, campos = {}) {
        const response = await Api.post('firenet/seguros', dadosBase(op, campos));
        if (response.data.erro === 'S') throw response;
        return response.data;
    }

    async function listar() {
        setCarregando(true);
        try {
            const data = await chamar('anexos');
            setAnexos(data.msg ?? []);
        } catch (error) {
            setAnexos([]);
            tratarCatch('SegurosAnexos listar', error, logout);
        }
        setCarregando(false);
    }

    // envio proprio do PettUpload: um arquivo por requisicao, pelo Api (URL e token).
    async function enviar(arquivo, progresso, sinal) {
        const formData = dadosBase('inseriranexo');
        formData.set('arquivo', arquivo);
        const response = await Api.post('firenet/seguros', formData, {
            signal: sinal,
            onUploadProgress: (evento) => { if (evento.total) progresso(Math.round(evento.loaded * 100 / evento.total)); },
        });
        if (response.data.token === 'expirado') { logout(); throw new Error('Sessão expirada.'); }
        if (response.data.erro === 'S') throw new Error(response.data.msg);
        setAnexos(response.data.msg ?? []);
        return response.data.msg;
    }

    async function baixar(item) {
        try {
            PettMensagem.carregando('Processando...', 'Baixando o arquivo...');
            const data = await chamar('anexo', { ARQUIVO: item.ARQUIVO });
            PettMensagem.fechar();
            baixarBase64(data.msg.ARQUIVO, data.msg.NOME, data.msg.TIPO);
        } catch (error) {
            PettMensagem.fechar();
            tratarCatch('SegurosAnexos baixar', error, logout);
        }
    }

    async function eliminar(item) {
        if (!await PettMensagem.confirmar('Eliminar anexo', `Eliminar o arquivo ${item.ARQUIVO}?`)) return;
        try {
            const data = await chamar('excluiranexo', { ARQUIVO: item.ARQUIVO });
            setAnexos(data.msg ?? []);
        } catch (error) {
            tratarCatch('SegurosAnexos eliminar', error, logout);
        }
    }

    // EnviarPorEmail1Click do Firenet: o assunto PAR_SEGUROSANEXOSEMAIL, a conta do vendedor do usuario e o arquivo anexado.
    async function email(item) {
        try {
            PettMensagem.carregando('Processando...', 'Preparando o e-mail...');
            const data = await chamar('emailanexo', { ARQUIVO: item.ARQUIVO });
            PettMensagem.fechar();
            const arquivos = (data.msg.ANEXOS ?? []).map(a => new File([base64ParaBytes(a.ARQUIVO)], a.NOME, { type: a.TIPO }));
            setEnvioEmail({ inicial: data.msg.EMAIL, anexos: arquivos });
        } catch (error) {
            PettMensagem.fechar();
            tratarCatch('SegurosAnexos email', error, logout);
        }
    }

    // os icones da linha nao disparam o clique da linha.
    const bodyAcoes = (r) => (
        <div className="d-flex justify-content-center align-items-center gap-1" onClick={(e) => e.stopPropagation()}>
            <Link to="" onClick={() => baixar(r)} title="Baixar"><PettIcon name="download"/></Link>
            <Link to="" onClick={() => email(r)} title="Enviar por e-mail"><PettIcon name="paper_plane"/></Link>
            <Link to="" onClick={() => eliminar(r)} title="Eliminar"><PettIcon name="trash"/></Link>
        </div>
    );

    function fechar() {
        setChaveUpload((k) => k + 1); // limpa a lista do PettUpload.
        onCloseModal();
    }

    return <>
        <PettModal show={showModal} size="lg" position="top" title={`Anexos do Seguro ${seguro?.SEG_CODIGO ?? ''}`} onHide={fechar}>
            <PettUpload key={chaveUpload} enviar={enviar} tamanhoMaximo={TAMANHO_MAXIMO}
                texto="Arraste os arquivos aqui ou clique para escolher (até 20 MB cada)" className="mb-3"/>

            <PettGrid listagem={anexos} rowSelect={baixar} emptyMessage={carregando ? 'Pesquisando...' : 'Nenhum anexo para este seguro.'}>
                <PettColumn field="ARQUIVO" header="Arquivo" sortable></PettColumn>
                <PettColumn field="TAMANHO" header="Tamanho" body={(r) => formatarTamanho(r.TAMANHO)} sortable align="right" alignHeader="right"></PettColumn>
                <PettColumn field="DATA" header="Data" body={(r) => formatarDataHora(r.DATA)} sortable align="center" alignHeader="center"></PettColumn>
                <PettColumn header="" body={bodyAcoes} align="center" width={100}></PettColumn>
            </PettGrid>

            <PettModal.Footer>
                <PettButton caption="Fechar" icone="cancel" click={fechar}/>
            </PettModal.Footer>
        </PettModal>

        <EmailsEnviar showModal={!!envioEmail} inicial={envioEmail?.inicial} anexosFixos={envioEmail?.anexos ?? []}
            onCloseModal={() => setEnvioEmail(null)}/>
    </>
}

export default SegurosAnexos;
