//Atualizacoes:
//2026.11.30 - Criada: certificado digital (A1, .pfx) da empresa, guardado na base dela pelo Phill (rota firenet/certificado).
//2026.12.09 - Avisos no PettAlert do pacote (antes div com as classes alert do Bootstrap).
//2026.12.17 - Badges do Bootstrap (span com className="badge") trocados pelo PettBadge.
import { useContext, useEffect, useState } from 'react';

import { PettAlert } from 'pett-componentes';
import { PettBadge } from 'pett-componentes';
import { PettButton } from 'pett-componentes';
import { PettFieldGroup } from 'pett-componentes';
import { PettFieldPass } from 'pett-componentes';
import { PettFieldView } from 'pett-componentes';
import { PettFile } from 'pett-componentes';
import { PettIf } from 'pett-componentes';
import { PettMensagem } from 'pett-componentes';
import { PettModal } from 'pett-componentes';

import Api from '../../Api';
import { AuthContext } from '../../Contextos/Auth';
import BarraOpcoes from '../../Componentes/BarraOpcoes';
import BarraSuperior from '../../Componentes/BarraSuperior';
import ColunaCentral from '../../Componentes/ColunaCentral';
import Loading from '../../Componentes/Loading';
import Rodape from '../../Componentes/Rodape';
import { formatarDataStr, formatarHora, tratarCatch } from '../../Funcoes';

const ENDPOINT = 'firenet/certificado';

// CNPJ (14) ou CPF (11) com a mascara; outro tamanho vai como veio.
const formatarDocumento = (doc) => {
    const d = String(doc ?? '').replace(/\D/g, '');
    if (d.length===14) return d.replace(/^(\d{2})(\d{3})(\d{3})(\d{4})(\d{2})$/, '$1.$2.$3/$4-$5');
    if (d.length===11) return d.replace(/^(\d{3})(\d{3})(\d{3})(\d{2})$/, '$1.$2.$3-$4');
    return doc ?? '';
};

// situacao pela quantidade de dias ate o vencimento.
const situacao = (dias) => {
    if (dias < 0)   return <PettBadge variant="red">VENCIDO HÁ {Math.abs(dias)} DIA(S)</PettBadge>;
    if (dias <= 30) return <PettBadge variant="yellow">VENCE EM {dias} DIA(S)</PettBadge>;
    return <PettBadge variant="green">VÁLIDO ({dias} DIAS)</PettBadge>;
};

function CertificadoDigital() {
    const { logout, empresaSelecionada } = useContext(AuthContext);
    const [ certificado, setCertificado ] = useState(null);
    const [ carregando, setCarregando ] = useState(true);
    const [ showEnviar, setShowEnviar ] = useState(false);
    const [ envio, setEnvio ] = useState({ arquivo: null, SENHA: '' });
    const [ enviando, setEnviando ] = useState(false);

    async function chamar(op, extras = {}) {
        const formData = new FormData();
        formData.set('op', op);
        formData.set('empresa', empresaSelecionada.value);
        for (const campo in extras) formData.set(campo, extras[campo]);
        const response = await Api.post(ENDPOINT, formData);
        if (response.data.erro==='S') throw response;
        return response.data.msg;
    }

    async function carregar() {
        setCarregando(true);
        try {
            setCertificado(await chamar('visualizar'));
        } catch (error) {
            setCertificado(null);
            tratarCatch('CertificadoDigital visualizar', error, logout);
        }
        setCarregando(false);
    }

    useEffect(() => {
        carregar();
        //eslint-disable-next-line
    },[]);

    function abrirEnviar() {
        setEnvio({ arquivo: null, SENHA: '' });
        setShowEnviar(true);
    }

    async function enviar() {
        if (!envio.arquivo) { PettMensagem.aviso('Ooops!', 'Selecione o arquivo do certificado (.pfx).'); return; }
        if (!envio.SENHA)   { PettMensagem.aviso('Ooops!', 'Informe a senha do certificado.'); return; }
        setEnviando(true);
        try {
            const dados = await chamar('enviar', { arquivo: envio.arquivo, SENHA: envio.SENHA });
            setCertificado(dados);
            setShowEnviar(false);
            setEnvio({ arquivo: null, SENHA: '' });
            PettMensagem.sucesso('Yessss!', 'Certificado digital enviado com sucesso.');
        } catch (error) {
            tratarCatch('CertificadoDigital enviar', error, logout);
        }
        setEnviando(false);
    }

    async function remover() {
        const confirmou = await PettMensagem.confirmar('Remover certificado?', 'Deseja remover o certificado digital desta empresa? As rotinas que usam o certificado deixarão de funcionar até um novo ser enviado.');
        if (!confirmou) return;
        try {
            setCertificado(await chamar('remover'));
            PettMensagem.sucesso('Yessss!', 'Certificado digital removido.');
        } catch (error) {
            tratarCatch('CertificadoDigital remover', error, logout);
        }
    }

    const temTabela = certificado?.TABELA==='S';
    const existe = certificado?.EXISTE==='S';

    return <>
        <BarraSuperior />
        <BarraOpcoes titulo="Certificado Digital" linkBack="/">
            <PettButton caption={existe ? 'Enviar novo certificado' : 'Enviar certificado'} icone="plus" click={abrirEnviar} condicional={temTabela}/>
            <PettButton caption="Remover" icone="minus" click={remover} condicional={existe}/>
        </BarraOpcoes>

        <ColunaCentral left="false" right="false" className="container-fluid pt-3">
            <Loading status={carregando}/>
            <PettIf condicional={!carregando && certificado!==null}>
                <PettFieldGroup className="mb-3">
                    <PettFieldView size="col-lg-6 col-12" label="EMPRESA" value={certificado?.EMP_NOME}/>
                    <PettFieldView size="col-lg-3 col-6" label="CNPJ DA EMPRESA" value={formatarDocumento(certificado?.EMP_CNPJ)}/>
                </PettFieldGroup>

                <PettIf condicional={!temTabela}>
                    <PettAlert variant="orange" className="mb-3">
                        A base desta empresa ainda não tem a tabela de certificados. Atualize o Firenet (versão 408 da base) e volte a esta tela.
                    </PettAlert>
                </PettIf>

                <PettIf condicional={temTabela && !existe}>
                    <PettAlert variant="blue" className="mb-3">
                        Nenhum certificado digital enviado. Use <b>Enviar certificado</b> para enviar o arquivo .pfx (certificado A1) e a senha dele.
                    </PettAlert>
                </PettIf>

                <PettIf condicional={existe}>
                    <h6 className="mb-1">Certificado atual</h6>
                    <PettFieldGroup className="mb-3">
                        <PettFieldView size="col-lg-6 col-12" label="TITULAR" value={certificado?.CER_TITULAR}/>
                        <PettFieldView size="col-lg-3 col-6" label="CNPJ/CPF" value={formatarDocumento(certificado?.CER_CNPJ)}/>
                        <PettFieldView size="col-lg-3 col-6" label="VALIDADE">
                            {formatarDataStr(certificado?.CER_DTVALIDADE)} {situacao(Number(certificado?.DIAS ?? 0))}
                        </PettFieldView>
                        <PettFieldView size="col-lg-6 col-12" label="CERTIFICADORA" value={certificado?.CER_CERTIFICADORA}/>
                        <PettFieldView size="col-lg-6 col-12" label="NÚMERO DE SÉRIE" value={certificado?.CER_NUMEROSERIE}/>
                        <PettFieldView size="col-lg-6 col-12" label="ARQUIVO" value={certificado?.CER_ARQUIVONOME}/>
                        <PettFieldView size="col-lg-6 col-12" label="ENVIADO POR" value={`${certificado?.CER_USUARIO ?? ''} em ${formatarDataStr(certificado?.CER_DTCADASTRO)} ${formatarHora(certificado?.CER_HRCADASTRO)}`}/>
                    </PettFieldGroup>
                </PettIf>
            </PettIf>
        </ColunaCentral>
        <Rodape />

        <PettModal show={showEnviar} title="Enviar certificado digital" size="md" fechar={false}>
            <div className="row g-1">
                <PettFile size="col-12" label="ARQUIVO DO CERTIFICADO (.PFX)" name="arquivo" accept=".pfx,.p12" placeholder="Selecione o arquivo .pfx" onChange={(e) => setEnvio(prev => ({ ...prev, arquivo: e.target.files?.[0] ?? null }))}/>
                <PettFieldPass size="col-12" label="SENHA DO CERTIFICADO" name="SENHA" value={envio.SENHA} set={setEnvio} feedback={false} toggleMask autoComplete="new-password"/>
                <div className="col-12 small text-muted mt-2">
                    O certificado precisa ser desta empresa (mesma raiz do CNPJ) e estar no prazo de validade.
                    O arquivo e a senha ficam só no servidor e não são mostrados de volta.
                </div>
            </div>
            <PettModal.Footer>
                <div className="w-100 d-flex justify-content-end gap-1">
                    <PettButton caption={enviando ? 'Enviando...' : 'Enviar'} icone={enviando ? 'loading_white' : 'checkmark'} animado={enviando} click={enviar} disabled={enviando}/>
                    <PettButton caption="Cancelar" icone="cancel" click={() => setShowEnviar(false)} disabled={enviando}/>
                </div>
            </PettModal.Footer>
        </PettModal>
    </>
}

export default CertificadoDigital;
