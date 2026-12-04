//Atualizacoes:
//2026.12.01 - Criado: modal de envio por WhatsApp (rota firenet/whatsapp do Phill). Busca os telefones do cliente (op contato),
//             deixa escolher ou digitar o numero e editar a mensagem, e chama a op de envio do documento (enviarboleto...).
import { useContext, useEffect, useState } from 'react';

import { PettButton } from 'pett-componentes';
import { PettFieldDrop } from 'pett-componentes';
import { PettFieldText } from 'pett-componentes';
import { PettFieldTextArea } from 'pett-componentes';
import { PettMensagem } from 'pett-componentes';
import { PettModal } from 'pett-componentes';

import Api from '../Api';
import { AuthContext } from '../Contextos/Auth';
import { tratarCatch } from '../Funcoes';

// props:
//  showModal, onCloseModal()
//  titulo: titulo do modal (ex.: 'Enviar boleto 123 por WhatsApp')
//  cliente: codigo do cliente (para sugerir os telefones)
//  mensagem: texto padrao (o usuario pode editar)
//  op: op de envio em firenet/whatsapp (ex.: 'enviarboleto')
//  dados: campos extras da op (ex.: { BOL_CODIGO: 123, RECIBO: '' })
function WhatsAppEnviar(props) {
    const { showModal, onCloseModal, titulo, cliente, mensagem, op, dados } = props;
    const { logout, empresaSelecionada } = useContext(AuthContext);
    const [ envio, setEnvio ] = useState({ FONE: '', NUMERO: '', MENSAGEM: mensagem ?? '' });
    const [ fones, setFones ] = useState([]);
    const [ enviando, setEnviando ] = useState(false);

    async function chamar(operacao, extras = {}) {
        const formData = new FormData();
        formData.set('op', operacao);
        formData.set('empresa', empresaSelecionada.value);
        for (const campo in extras) formData.set(campo, extras[campo] ?? '');
        const response = await Api.post('firenet/whatsapp', formData);
        if (response.data.erro==='S') throw response;
        return response.data.msg;
    }

    useEffect(() => {
        if (!cliente) return;
        (async () => {
            try {
                const contato = await chamar('contato', { CLIENTE: cliente });
                const lista = (contato.FONES ?? []).map((fone) => ({ value: fone, label: fone }));
                setFones(lista);
                if (lista.length > 0) setEnvio(prev => ({ ...prev, FONE: lista[0].value, NUMERO: lista[0].value.replace(/\D/g, '') }));
            } catch (error) {
                tratarCatch('WhatsAppEnviar contato', error, logout);
            }
        })();
        //eslint-disable-next-line
    },[cliente]);

    // escolher um telefone do cadastro preenche o numero (que continua editavel).
    function escolherFone(e) {
        const valor = e?.value ?? '';
        setEnvio(prev => ({ ...prev, FONE: valor, NUMERO: String(valor).replace(/\D/g, '') }));
    }

    async function enviar() {
        if (!envio.NUMERO) { PettMensagem.aviso('Ooops!', 'Informe o número do WhatsApp com DDD.'); return; }
        setEnviando(true);
        try {
            const resposta = await chamar(op, { ...dados, NUMERO: envio.NUMERO, MENSAGEM: envio.MENSAGEM });
            PettMensagem.sucesso('Yessss!', resposta);
            onCloseModal(true);
        } catch (error) {
            tratarCatch('WhatsAppEnviar '+op, error, logout);
        }
        setEnviando(false);
    }

    return (
        <PettModal show={showModal} title={titulo} fechar={false} size="md">
            <div className="row g-1 mb-1">
                <PettFieldDrop size="col-6" label="TELEFONES DO CLIENTE" name="FONE" value={envio.FONE} options={fones} onChange={escolherFone} disabled={enviando || fones.length===0}/>
                <PettFieldText size="col-6" label="WHATSAPP (COM DDD)" name="NUMERO" value={envio.NUMERO} set={setEnvio} keyfilter="int" disabled={enviando}/>
            </div>
            <div className="row g-1 mb-1">
                <PettFieldTextArea size="col-12" label="MENSAGEM" name="MENSAGEM" value={envio.MENSAGEM} set={setEnvio} rows={6} disabled={enviando}/>
            </div>
            <PettModal.Footer>
                <div className="w-100 d-flex justify-content-end gap-1">
                    <PettButton caption={enviando ? 'Enviando...' : 'Enviar'} icone={enviando ? 'loading_white' : 'paper_plane'} animado={enviando} click={enviar} disabled={enviando}/>
                    <PettButton caption="Fechar" icone="cancel" click={() => onCloseModal(false)} disabled={enviando}/>
                </div>
            </PettModal.Footer>
        </PettModal>
    );
}

export default WhatsAppEnviar;
