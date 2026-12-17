//Atualizacoes:
//2026.12.01 - Criada: WhatsApp da empresa pelo Bon (Evolution API, rota firenet/whatsapp do Phill): situacao, conectar o numero
//             pelo QR Code, desconectar e mensagem de teste. Cada empresa conecta o proprio numero.
//2026.12.07 - Conectar manda RECRIAR=S no primeiro pedido: o Phill apaga e cria de novo a instancia, para o numero novo nao herdar os
//             chats, contatos e o perfil do numero anterior.
//2026.12.09 - Avisos no PettAlert do pacote (antes div com as classes alert do Bootstrap).
//2026.12.17 - Badges do Bootstrap (span com className="badge") trocados pelo PettBadge.
import { useContext, useEffect, useRef, useState } from 'react';

import { PettAlert } from 'pett-componentes';
import { PettBadge } from 'pett-componentes';
import { PettButton } from 'pett-componentes';
import { PettFieldGroup } from 'pett-componentes';
import { PettFieldText } from 'pett-componentes';
import { PettFieldTextArea } from 'pett-componentes';
import { PettFieldView } from 'pett-componentes';
import { PettIf } from 'pett-componentes';
import { PettMensagem } from 'pett-componentes';

import Api from '../../Api';
import { AuthContext } from '../../Contextos/Auth';
import BarraOpcoes from '../../Componentes/BarraOpcoes';
import BarraSuperior from '../../Componentes/BarraSuperior';
import ColunaCentral from '../../Componentes/ColunaCentral';
import Loading from '../../Componentes/Loading';
import Rodape from '../../Componentes/Rodape';
import { tratarCatch } from '../../Funcoes';

const ENDPOINT = 'firenet/whatsapp';

const descricaoEstado = {
    open: <PettBadge variant="green">CONECTADO</PettBadge>,
    connecting: <PettBadge variant="yellow">AGUARDANDO A LEITURA DO QR CODE</PettBadge>,
    close: <PettBadge variant="red">DESCONECTADO</PettBadge>,
    inexistente: <PettBadge variant="gray">NÚMERO AINDA NÃO CONECTADO</PettBadge>,
};

// 55 + DDD + numero -> +55 (41) 99999-9999.
const formatarNumero = (numero) => {
    const d = String(numero ?? '').replace(/\D/g, '');
    if (d.length===13) return d.replace(/^(\d{2})(\d{2})(\d{5})(\d{4})$/, '+$1 ($2) $3-$4');
    if (d.length===12) return d.replace(/^(\d{2})(\d{2})(\d{4})(\d{4})$/, '+$1 ($2) $3-$4');
    return numero ?? '';
};

function WhatsApp() {
    const { logout, empresaSelecionada } = useContext(AuthContext);
    const [ situacao, setSituacao ] = useState(null);
    const [ carregando, setCarregando ] = useState(true);
    const [ conectando, setConectando ] = useState(false);
    const [ qrcode, setQrcode ] = useState('');
    const [ teste, setTeste ] = useState({ NUMERO: '', MENSAGEM: 'Teste de envio pelo Angus.' });
    const [ enviando, setEnviando ] = useState(false);
    const espera = useRef(null);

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
            setSituacao(await chamar('situacao'));
        } catch (error) {
            setSituacao(null);
            tratarCatch('WhatsApp situacao', error, logout);
        }
        setCarregando(false);
    }

    function pararEspera() {
        if (espera.current) clearInterval(espera.current);
        espera.current = null;
    }

    useEffect(() => {
        carregar();
        return pararEspera;
        //eslint-disable-next-line
    },[]);

    // mostra o QR Code e consulta a situacao a cada 3 s ate conectar. A cada 30 s pede um QR Code novo (o antigo expira).
    async function conectar() {
        pararEspera();
        setConectando(true);
        try {
            // RECRIAR: a instancia antiga e apagada e criada de novo (o numero novo nao herda os dados do anterior). As renovacoes
            // do QR Code, abaixo, vao sem o campo para nao derrubar um pareamento em andamento.
            const dados = await chamar('conectar', { RECRIAR: 'S' });
            if (dados.ESTADO==='open') {
                setConectando(false);
                setQrcode('');
                await carregar();
                return;
            }
            setQrcode(dados.QRCODE ?? '');
            let voltas = 0;
            espera.current = setInterval(async () => {
                voltas++;
                try {
                    const atual = await chamar('situacao');
                    setSituacao(atual);
                    if (atual.ESTADO==='open') {
                        pararEspera();
                        setConectando(false);
                        setQrcode('');
                        PettMensagem.sucesso('Yessss!', 'WhatsApp conectado.');
                        return;
                    }
                    if (voltas % 10 === 0) {
                        const novo = await chamar('conectar');
                        setQrcode(novo.QRCODE ?? '');
                    }
                    if (voltas >= 60) { // 3 minutos
                        pararEspera();
                        setConectando(false);
                        setQrcode('');
                        PettMensagem.aviso('Ooops!', 'O QR Code não foi lido a tempo. Clique em Conectar de novo.');
                    }
                } catch (error) {
                    pararEspera();
                    setConectando(false);
                    tratarCatch('WhatsApp conectar', error, logout);
                }
            }, 3000);
        } catch (error) {
            setConectando(false);
            tratarCatch('WhatsApp conectar', error, logout);
        }
    }

    function cancelarConexao() {
        pararEspera();
        setConectando(false);
        setQrcode('');
        carregar();
    }

    async function desconectar() {
        const confirmou = await PettMensagem.confirmar('Desconectar o WhatsApp?', 'O Angus deixará de enviar mensagens por este número até ele ser conectado de novo pelo QR Code.');
        if (!confirmou) return;
        try {
            await chamar('desconectar');
            PettMensagem.sucesso('Yessss!', 'WhatsApp desconectado.');
            await carregar();
        } catch (error) {
            tratarCatch('WhatsApp desconectar', error, logout);
        }
    }

    async function enviarTeste() {
        if (!teste.NUMERO) { PettMensagem.aviso('Ooops!', 'Informe o número com DDD.'); return; }
        setEnviando(true);
        try {
            PettMensagem.sucesso('Yessss!', await chamar('enviartexto', teste));
        } catch (error) {
            tratarCatch('WhatsApp enviartexto', error, logout);
        }
        setEnviando(false);
    }

    const configurado = situacao?.CONFIGURADO==='S';
    const conectado = situacao?.ESTADO==='open';

    return <>
        <BarraSuperior />
        <BarraOpcoes titulo="WhatsApp" linkBack="/">
            <PettButton caption="Conectar" icone="plus" click={conectar} condicional={configurado && !conectado && !conectando}/>
            <PettButton caption="Cancelar" icone="cancel" click={cancelarConexao} condicional={conectando}/>
            <PettButton caption="Desconectar" icone="minus" click={desconectar} condicional={conectado}/>
            <PettButton caption="Atualizar" icone="reset" click={carregar} condicional={!conectando}/>
        </BarraOpcoes>

        <ColunaCentral left="false" right="false" className="container-fluid pt-3">
            <Loading status={carregando}/>
            <PettIf condicional={!carregando && situacao!==null}>
                <PettIf condicional={!configurado}>
                    <PettAlert variant="orange" className="mb-3">
                        O servidor de WhatsApp (Bon) ainda não está configurado no Phill. Peça ao suporte da Runtime para configurar.
                    </PettAlert>
                </PettIf>

                <PettIf condicional={configurado}>
                    <PettFieldGroup className="mb-3">
                        <PettFieldView size="col-lg-4 col-12" label="SITUAÇÃO">{descricaoEstado[situacao?.ESTADO] ?? situacao?.ESTADO}</PettFieldView>
                        <PettFieldView size="col-lg-4 col-6" label="NÚMERO" value={formatarNumero(situacao?.NUMERO)}/>
                        <PettFieldView size="col-lg-4 col-6" label="NOME NO WHATSAPP" value={situacao?.NOME}/>
                    </PettFieldGroup>

                    <PettIf condicional={!conectado && !conectando}>
                        <PettAlert variant="blue" className="mb-3">
                            Clique em <b>Conectar</b> e leia o QR Code com o celular do número da empresa: WhatsApp → <b>Aparelhos conectados</b> → <b>Conectar aparelho</b>.
                            Use, de preferência, um número do WhatsApp Business.
                        </PettAlert>
                    </PettIf>

                    <PettIf condicional={conectando}>
                        <div className="d-flex flex-column align-items-center my-3">
                            <PettIf condicional={qrcode!==''}>
                                <img src={qrcode} alt="QR Code do WhatsApp" style={{ width: 280, height: 280, background: '#fff', padding: 8 }}/>
                            </PettIf>
                            <PettIf condicional={qrcode===''}>
                                <PettAlert variant="neutral" icone={false} style={{ width: 'auto' }}>Gerando o QR Code...</PettAlert>
                            </PettIf>
                            <div className="mt-2 text-center">Leia o QR Code no celular: WhatsApp → Aparelhos conectados → Conectar aparelho.<br/>Esta tela atualiza sozinha quando conectar.</div>
                        </div>
                    </PettIf>

                    <PettIf condicional={conectado}>
                        <h6 className="mb-1">Mensagem de teste</h6>
                        <div className="row g-1 mb-1">
                            <PettFieldText size="col-lg-3 col-md-4 col-12" label="NÚMERO (COM DDD)" name="NUMERO" value={teste.NUMERO} set={setTeste} keyfilter="int"/>
                        </div>
                        <div className="row g-1 mb-1">
                            <PettFieldTextArea size="col-lg-6 col-12" label="MENSAGEM" name="MENSAGEM" value={teste.MENSAGEM} set={setTeste} rows={3}/>
                        </div>
                        <PettButton caption={enviando ? 'Enviando...' : 'Enviar teste'} icone={enviando ? 'loading_white' : 'paper_plane'} animado={enviando} click={enviarTeste} disabled={enviando}/>
                    </PettIf>
                </PettIf>

                {/* condicao 1b da licenca da Evolution API: informar no sistema que ela e usada. */}
                <div className="small mt-4">
                    A integração com o WhatsApp usa a <a href="https://github.com/evolution-foundation/evolution-api" target="_blank" rel="noreferrer">Evolution API</a> (Evolution Foundation, licença Apache 2.0).
                </div>
            </PettIf>
        </ColunaCentral>
        <Rodape />
    </>
}

export default WhatsApp;
