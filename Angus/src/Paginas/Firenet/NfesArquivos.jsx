//Atualizacoes:
//2026.12.03 - Criado: arquivos XML da NF-e (ArquivosXMLDaNFe1Click/FormNfeArquivosXML do Firenet): lista os XMLs da nota na pasta do
//             Phill, mostra o conteudo e baixa o arquivo ou o ZIP dos XMLs (SalvarZIPXMLsComo1Click).
//2026.12.11 - Serve tambem a NFS-e (props endpoint, chave, documento e podeZip; ops arquivos, xml e zip de firenet/nfses).
import { useContext, useEffect, useState } from 'react';

import { PettButton } from 'pett-componentes';
import { PettColumn } from 'pett-componentes';
import { PettGrid } from 'pett-componentes';
import { PettIf } from 'pett-componentes';
import { PettMensagem } from 'pett-componentes';
import { PettModal } from 'pett-componentes';

import Api from '../../Api';
import { AuthContext } from '../../Contextos/Auth';
import { base64ParaBytes, baixarBase64, tratarCatch } from '../../Funcoes';

// indenta o XML (vem numa linha so) para leitura.
function formatarXml(xml) {
    let nivel = 0;
    return String(xml ?? '').replace(/>\s*</g, '>\n<').split('\n').map(linha => {
        if (/^<\/\w/.test(linha)) nivel--;
        const resultado = '  '.repeat(Math.max(nivel, 0)) + linha;
        if (/^<\w[^>]*[^/]>$/.test(linha) || (/^<\w[^>]*>$/.test(linha) && !/\/>$/.test(linha))) nivel++;
        return resultado;
    }).join('\n');
}

const formatarTamanho = (bytes) => {
    const n = Number(bytes ?? 0);
    return n >= 1024 ? (n / 1024).toFixed(1).replace('.', ',') + ' KB' : n + ' bytes';
};

const formatarDataHora = (valor) => {
    const d = new Date(valor);
    if (isNaN(d.getTime())) return '';
    return d.toLocaleDateString('pt-BR') + ' ' + d.toLocaleTimeString('pt-BR');
};

// props: showModal, onCloseModal() e o documento:
//  NF-e: nfe (NFE_CODIGO, NFE_STATUS);
//  outros: endpoint (ex.: 'firenet/nfses'), chave (ex.: { NFS_CODIGO: 1 }), documento (texto do titulo, ex.: 'da NFS-e 1') e
//  podeZip (mostra o Baixar ZIP).
function NfesArquivos(props) {
    const { showModal, onCloseModal, nfe } = props;
    const endpoint = props.endpoint ?? 'firenet/nfes';
    const chave = props.chave ?? { NFE_CODIGO: nfe?.NFE_CODIGO };
    const documento = props.documento ?? ('da NF-e ' + (nfe?.NFE_CODIGO ?? ''));
    const podeZip = props.podeZip ?? (nfe?.NFE_STATUS !== 'A');
    const codigo = Object.values(chave).join('-');
    const { logout, empresaSelecionada } = useContext(AuthContext);
    const [ arquivos, setArquivos ] = useState([]);
    const [ carregando, setCarregando ] = useState(false);
    const [ atual, setAtual ] = useState(null); // { NOME, ARQUIVO (base64), TEXTO }

    async function chamar(op, extras = {}) {
        const formData = new FormData();
        formData.set('op', op);
        formData.set('empresa', empresaSelecionada.value);
        for (const campo in chave) formData.set(campo, chave[campo] ?? '');
        for (const campo in extras) formData.set(campo, extras[campo] ?? '');
        const response = await Api.post(endpoint, formData);
        if (response.data.erro === 'S') throw response;
        return response.data.msg;
    }

    useEffect(() => {
        if (!showModal || !codigo) return;
        setAtual(null);
        setCarregando(true);
        (async () => {
            try {
                setArquivos(await chamar('arquivos'));
            } catch (error) {
                tratarCatch('NfesArquivos arquivos', error, logout);
            }
            setCarregando(false);
        })();
        //eslint-disable-next-line
    }, [showModal, codigo]);

    async function abrir(item) {
        try {
            const dados = await chamar('xml', { NOME: item.NOME });
            const texto = new TextDecoder('utf-8').decode(base64ParaBytes(dados.ARQUIVO));
            setAtual({ ...dados, TEXTO: formatarXml(texto) });
        } catch (error) {
            tratarCatch('NfesArquivos xml', error, logout);
        }
    }

    async function baixarZip() {
        PettMensagem.carregando('Processando...', 'Gerando o ZIP dos XMLs...');
        try {
            const dados = await chamar('zip');
            PettMensagem.fechar();
            baixarBase64(dados.ARQUIVO, dados.NOME, 'application/zip');
        } catch (error) {
            PettMensagem.fechar();
            tratarCatch('NfesArquivos zip', error, logout);
        }
    }

    return (
        <PettModal show={showModal} title={'Arquivos XML ' + documento} fechar={false} size="lg">
            <PettIf condicional={!carregando && arquivos.length === 0}>
                <div className="p-3 text-center">Nenhum arquivo XML {documento} no servidor.</div>
            </PettIf>
            <PettIf condicional={arquivos.length > 0}>
                <PettGrid listagem={arquivos} rowSelect={abrir}>
                    <PettColumn field="NOME" header="Arquivo"></PettColumn>
                    <PettColumn field="TAMANHO" header="Tamanho" body={(row) => formatarTamanho(row.TAMANHO)} align="right" alignHeader="right"></PettColumn>
                    <PettColumn field="DATA" header="Data" body={(row) => formatarDataHora(row.DATA)} align="center" alignHeader="center"></PettColumn>
                </PettGrid>
            </PettIf>
            <PettIf condicional={!!atual}>
                <div className="mt-3 mb-1 fw-bold">{atual?.NOME}</div>
                <pre style={{ maxHeight: '50vh', overflow: 'auto', fontSize: '.8rem', padding: '8px', margin: 0, whiteSpace: 'pre',
                              background: 'var(--pett-page-bg)', color: 'var(--pett-color-text)', border: '1px solid var(--pett-color-border)' }}>
                    {atual?.TEXTO}
                </pre>
            </PettIf>

            <PettModal.Footer>
                <div className="w-100 d-flex justify-content-end gap-1">
                    <PettButton caption="Baixar XML" icone="download1" click={() => baixarBase64(atual.ARQUIVO, atual.NOME, 'application/xml')} condicional={!!atual}/>
                    <PettButton caption="Baixar ZIP" icone="download1" click={baixarZip} condicional={podeZip && arquivos.length > 0}/>
                    <PettButton caption="Fechar" icone="cancel" click={() => onCloseModal()}/>
                </div>
            </PettModal.Footer>
        </PettModal>
    );
}

export default NfesArquivos;
