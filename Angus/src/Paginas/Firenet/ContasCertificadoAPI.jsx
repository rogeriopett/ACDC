//Atualizacoes:
//2026.12.01 - Criado: envio do certificado (.crt) e da chave (.key) da integracao com a API do banco (Inter), ops certificadoapi e
//             removercertificadoapi de firenet/contas. Os arquivos ficam so no servidor (CON_CERTIFICADOCRT/CON_CERTIFICADOKEY).
//2026.12.01 - Texto de ajuda tambem para o Sicoob (certificado A1 da empresa em PEM) e aceita .cer.
//2026.12.01 - Texto de ajuda do Sicredi e do Banco do Brasil (certificado opcional).
//2026.12.01 - Texto de ajuda do Santander, Itau, Bradesco e C6 (certificado obrigatorio).
//2026.12.09 - Avisos no PettAlert do pacote (antes div com as classes alert do Bootstrap).
import { useContext, useState } from 'react';

import { PettAlert } from 'pett-componentes';
import { PettButton } from 'pett-componentes';
import { PettFile } from 'pett-componentes';
import { PettIf } from 'pett-componentes';
import { PettMensagem } from 'pett-componentes';
import { PettModal } from 'pett-componentes';

import Api from '../../Api';
import { AuthContext } from '../../Contextos/Auth';
import { tratarCatch } from '../../Funcoes';

// props: conta (registro visualizado); onCloseModal(registro) devolve a conta atualizada, ou nada ao fechar.
function ContasCertificadoAPI(props) {
    const { showModal, conta, onCloseModal } = props;
    const { logout, empresaSelecionada } = useContext(AuthContext);
    const [ arquivos, setArquivos ] = useState({ CRT: null, KEY: null });
    const [ enviando, setEnviando ] = useState(false);

    const situacao = conta?.CERTIFICADOAPI;

    async function chamar(op, extras = {}) {
        const formData = new FormData();
        formData.set('op', op);
        formData.set('empresa', empresaSelecionada.value);
        formData.set('CON_CODIGO', conta.CON_CODIGO);
        for (const campo in extras) formData.set(campo, extras[campo]);
        const response = await Api.post('firenet/contas', formData);
        if (response.data.erro === 'S') throw response;
        return response.data.msg;
    }

    async function enviar() {
        if (!arquivos.CRT) { PettMensagem.aviso('Ooops!', 'Selecione o arquivo do certificado (.crt).'); return; }
        if (!arquivos.KEY) { PettMensagem.aviso('Ooops!', 'Selecione o arquivo da chave privada (.key).'); return; }
        setEnviando(true);
        try {
            const registro = await chamar('certificadoapi', { CRT: arquivos.CRT, KEY: arquivos.KEY });
            setArquivos({ CRT: null, KEY: null });
            PettMensagem.sucesso('Yessss!', 'Certificado da API enviado com sucesso.');
            onCloseModal(registro);
        } catch (error) {
            tratarCatch('ContasCertificadoAPI enviar', error, logout);
        }
        setEnviando(false);
    }

    async function remover() {
        const confirmou = await PettMensagem.confirmar('Remover certificado?', 'Deseja remover o certificado e a chave da API desta conta? A comunicação com o banco deixará de funcionar até um novo ser enviado.');
        if (!confirmou) return;
        try {
            const registro = await chamar('removercertificadoapi');
            PettMensagem.sucesso('Yessss!', 'Certificado da API removido.');
            onCloseModal(registro);
        } catch (error) {
            tratarCatch('ContasCertificadoAPI remover', error, logout);
        }
    }

    return (
        <PettModal show={showModal} title={'Certificado da API do Banco - '+(conta?.CON_NOME ?? '')} size="md" fechar={false}>
            <PettIf condicional={situacao==='X'}>
                <PettAlert variant="orange" className="mb-3">
                    A base desta empresa ainda não tem os campos do certificado da API (CON_CERTIFICADOCRT e CON_CERTIFICADOKEY). Atualize o Firenet.
                </PettAlert>
            </PettIf>
            <PettIf condicional={situacao==='S'}>
                <PettAlert variant="green" className="mb-3">Esta conta já tem o certificado e a chave da API. Envie de novo só para trocar.</PettAlert>
            </PettIf>
            <PettIf condicional={situacao!=='S' && situacao!=='X'}>
                <PettAlert variant="blue" className="mb-3">Esta conta ainda não tem o certificado da API.</PettAlert>
            </PettIf>

            <div className="row g-1 mb-1">
                <PettFile size="col-12" label="CERTIFICADO (.CRT)" name="CRT" accept=".crt,.pem,.cer" placeholder="Selecione o arquivo .crt ou .pem" disabled={situacao==='X'} onChange={(e) => setArquivos(prev => ({ ...prev, CRT: e.target.files?.[0] ?? null }))}/>
            </div>
            <div className="row g-1 mb-1">
                <PettFile size="col-12" label="CHAVE PRIVADA (.KEY)" name="KEY" accept=".key,.pem" placeholder="Selecione o arquivo .key" disabled={situacao==='X'} onChange={(e) => setArquivos(prev => ({ ...prev, KEY: e.target.files?.[0] ?? null }))}/>
            </div>
            <div className="small text-muted mt-2">
                Banco Inter: os dois arquivos são baixados no internet banking, na integração criada para a API (junto com o Client ID e o Client Secret).
                Sicoob: é o certificado A1 da empresa exportado em PEM (certificado em .pem/.crt e chave privada sem senha em .key).
                Sicredi: não precisa de certificado (a API usa a chave x-api-key, o usuário e o código de acesso da conta); se enviar, ele vai junto.
                Banco do Brasil: não precisa de certificado (a API usa o Client ID, o Client Secret e a chave do aplicativo); se enviar, ele vai junto.
                Santander, Itaú, Bradesco e C6 Bank: o certificado é obrigatório (o da integração, gerado no portal do banco, ou o A1 da empresa, conforme o banco), em PEM.
                Os arquivos ficam só no servidor e não são mostrados de volta.
            </div>

            <PettModal.Footer>
                <div className="w-100 d-flex justify-content-end gap-1">
                    <PettButton caption={enviando ? 'Enviando...' : 'Enviar'} icone={enviando ? 'loading_white' : 'checkmark'} animado={enviando} click={enviar} disabled={enviando || situacao==='X'}/>
                    <PettButton caption="Remover" icone="minus" click={remover} condicional={situacao==='S'} disabled={enviando}/>
                    <PettButton caption="Fechar" icone="cancel" click={() => onCloseModal()} disabled={enviando}/>
                </div>
            </PettModal.Footer>
        </PettModal>
    );
}

export default ContasCertificadoAPI;
