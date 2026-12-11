//Atualizacoes:
//2026.12.02 - Criado a partir do FormEmailsEnviar do Firenet (op enviar de firenet/emails): conta (remetente), cliente
//             (destinatarios = e-mails do cadastro), vendedor, assunto (o texto do assunto vira a mensagem), copia oculta,
//             confirmacao de leitura, mensagem em HTML ou texto, assinatura da conta e ate 3 anexos.
//2026.12.02 - Props inicial (cliente e vendedor ja preenchidos) e anexosFixos (ex.: PDF do pedido), para o envio a partir de outras telas.
//2026.12.02 - E-mail novo comeca com o vendedor do usuario logado (useVendedorUsuario), como o AfterInsert do Firenet.
//2026.12.07 - inicial com EMA_DESTINATARIOS (ex.: carta de correcao da NF-e, que vem com conta, assunto e destinatarios prontos):
//             mantem os destinatarios (nao busca os do cliente) e sair dos campos de conta e assunto sem mudar o codigo nao refaz a busca.
//2026.12.09 - Avisos no PettAlert do pacote (antes div com as classes alert do Bootstrap).
import { useContext, useEffect, useRef, useState } from 'react';

import { PettAlert } from 'pett-componentes';
import { PettButton } from 'pett-componentes';
import { PettEditor } from 'pett-componentes';
import { PettFieldDrop } from 'pett-componentes';
import { PettFieldLoc } from 'pett-componentes';
import { PettFieldText } from 'pett-componentes';
import { PettFieldTextArea } from 'pett-componentes';
import { PettFile } from 'pett-componentes';
import { PettIf } from 'pett-componentes';
import { PettMensagem } from 'pett-componentes';
import { PettModal } from 'pett-componentes';
import { PettTab } from 'pett-componentes';
import { PettTabPanel } from 'pett-componentes';

import Api from '../../Api';
import { AuthContext } from '../../Contextos/Auth';
import { useLocalizar, ASSUNTOS, EMAILSCONTAS, VENDEDORES } from '../../Hooks/useLocalizar';
import { useVendedorUsuario } from '../../Hooks/useVendedorUsuario';
import AssuntosLoc from '../../Componentes/Localizadores/AssuntosLoc';
import ClientesLoc from '../../Componentes/Localizadores/ClientesLoc';
import EmailsContasLoc from '../../Componentes/Localizadores/EmailsContasLoc';
import VendedoresLoc from '../../Componentes/Localizadores/VendedoresLoc';
import { selectSimNao } from '../../Combox';
import { tratarCatch } from '../../Funcoes';

// a conta traz a assinatura e a confirmacao (DBEdit2Exit do Firenet); o assunto traz o texto (DBEdit6Exit).
const mapaContas     = { EMA_EMAILCONTA: 'EMC_CODIGO', EMC_NOME: 'EMC_NOME', EMA_ASSINATURA: 'EMC_ASSINATURA', EMA_CONFIRMACAO: 'EMC_CONFIRMACAO' };
const mapaAssuntos   = { EMA_ASSUNTO: 'ASS_CODIGO', ASS_DESCRICAO: 'ASS_DESCRICAO', EMA_MENSAGEM: 'ASS_TEXTO', EMA_HTML: 'ASS_HTML' };
const mapaVendedores = { EMA_VENDEDOR: 'VEN_CODIGO', VEN_NOME: 'VEN_NOME' };

const novoEmail = {
    EMA_CODIGO: '',
    EMA_EMAILCONTA: '',
    EMC_NOME: '',
    EMA_CLIENTE: '',
    CLI_NOME: '',
    EMA_VENDEDOR: '',
    VEN_NOME: '',
    EMA_ASSUNTO: '',
    ASS_DESCRICAO: '',
    EMA_DESTINATARIOS: '',
    EMA_COPIAOCULTA: '',
    EMA_CONFIRMACAO: 'N',
    EMA_HTML: 'S',
    EMA_MENSAGEM: '',
    EMA_ASSINATURA: '',
};

// props: showModal; email = registro para reenviar (ou nada para um novo); onCloseModal(registroEnviado?).
//  inicial: campos de um e-mail novo ja preenchidos (ex.: { EMA_CLIENTE, EMA_VENDEDOR, VEN_NOME }); os destinatarios vem do cliente.
//  anexosFixos: arquivos (File) que vao junto sem o usuario escolher (ex.: PDF do pedido); ocupam as primeiras vagas dos 3 anexos.
function EmailsEnviar(props) {
    const { showModal, email, inicial, anexosFixos = [], onCloseModal } = props;
    const { logout, empresaSelecionada } = useContext(AuthContext);
    const { localizar } = useLocalizar();
    const [ envio, setEnvio ] = useState(() => email ? { ...novoEmail, ...email } : { ...novoEmail, ...inicial });
    // e-mail novo sem vendedor (ex.: o do pedido) fica com o do usuario logado (AfterInsert do Firenet).
    useVendedorUsuario((v) => { if (!email) setEnvio(prev => prev.EMA_VENDEDOR ? prev : { ...prev, EMA_VENDEDOR: v.VEN_CODIGO, VEN_NOME: v.VEN_NOME }); });
    const vagas = ['ANEXO1', 'ANEXO2', 'ANEXO3'].slice(0, Math.max(0, 3 - anexosFixos.length));
    const [ anexos, setAnexos ] = useState({ ANEXO1: null, ANEXO2: null, ANEXO3: null });
    const [ enviando, setEnviando ] = useState(false);
    const [ aba, setAba ] = useState(0);
    const [ showContasLoc, setShowContasLoc ] = useState(false);
    const [ showClientesLoc, setShowClientesLoc ] = useState(false);
    const [ showVendedoresLoc, setShowVendedoresLoc ] = useState(false);
    const [ showAssuntosLoc, setShowAssuntosLoc ] = useState(false);
    // codigos ja aplicados: sair do campo sem mudar o codigo nao refaz a busca (nao perde o texto editado).
    const aplicados = useRef({ conta: String((email ?? inicial)?.EMA_EMAILCONTA ?? ''), cliente: String(email?.EMA_CLIENTE ?? ''), assunto: String((email ?? inicial)?.EMA_ASSUNTO ?? '') });

    const reenvio = !!email?.EMA_CODIGO;
    const anexosAnteriores = [email?.EMA_ANEXO, email?.EMA_ANEXO2, email?.EMA_ANEXO3].filter(Boolean);

    function mudou(campo, valor) {
        const codigo = String(valor ?? '');
        if (codigo === aplicados.current[campo]) return false;
        aplicados.current[campo] = codigo;
        return true;
    }

    const aplicarConta   = (codigo) => { if (mudou('conta', codigo)) localizar(EMAILSCONTAS, codigo, setEnvio, mapaContas); };
    const aplicarAssunto = (codigo) => { if (mudou('assunto', codigo)) localizar(ASSUNTOS, codigo, setEnvio, mapaAssuntos); };

    // DBEdit5Exit do Firenet: destinatarios = CLI_EMAIL + CLI_EMAIL2; o vendedor vem do cliente
    // (com manterVendedor, fica o que ja veio preenchido, ex.: o vendedor do pedido).
    async function aplicarCliente(codigo, manterVendedor = false) {
        if (!mudou('cliente', codigo)) return;
        if (!codigo) {
            setEnvio(prev => ({ ...prev, EMA_CLIENTE: '', CLI_NOME: '', EMA_DESTINATARIOS: '' }));
            return;
        }
        const formData = new FormData();
        formData.set('op', 'cliente');
        formData.set('empresa', empresaSelecionada.value);
        formData.set('CLIENTE', codigo);
        try {
            const response = await Api.post('firenet/emails', formData);
            if (response.data.erro === 'S') throw response;
            const dados = response.data.msg;
            setEnvio(prev => {
                const usarCliente = dados.EMA_VENDEDOR && !(manterVendedor && prev.EMA_VENDEDOR);
                return { ...prev, ...dados, EMA_VENDEDOR: usarCliente ? dados.EMA_VENDEDOR : prev.EMA_VENDEDOR, VEN_NOME: usarCliente ? dados.VEN_NOME : prev.VEN_NOME };
            });
        } catch (error) {
            setEnvio(prev => ({ ...prev, EMA_CLIENTE: '', CLI_NOME: '', EMA_DESTINATARIOS: '' }));
            aplicados.current.cliente = '';
            tratarCatch('EmailsEnviar cliente', error, logout);
        }
    }

    // e-mail novo com o cliente ja preenchido: busca os destinatarios (se nao vieram prontos).
    useEffect(() => {
        if (!email && inicial?.EMA_CLIENTE) {
            if (inicial.EMA_DESTINATARIOS) aplicados.current.cliente = String(inicial.EMA_CLIENTE);
            else aplicarCliente(inicial.EMA_CLIENTE, true);
        }
        //eslint-disable-next-line
    },[]);

    async function enviar() {
        if (!envio.EMA_EMAILCONTA)    { PettMensagem.aviso('Ooops!', 'Informe a conta de e-mail (remetente).'); return; }
        if (!envio.EMA_CLIENTE)       { PettMensagem.aviso('Ooops!', 'Informe o cliente.'); return; }
        if (!envio.EMA_VENDEDOR)      { PettMensagem.aviso('Ooops!', 'Informe o vendedor.'); return; }
        if (!envio.EMA_ASSUNTO)       { PettMensagem.aviso('Ooops!', 'Informe o assunto.'); return; }
        if (!envio.EMA_DESTINATARIOS) { PettMensagem.aviso('Ooops!', 'Informe os e-mails dos destinatários.'); return; }

        const formData = new FormData();
        formData.set('op', 'enviar');
        formData.set('empresa', empresaSelecionada.value);
        ['EMA_CODIGO', 'EMA_EMAILCONTA', 'EMA_CLIENTE', 'EMA_VENDEDOR', 'EMA_ASSUNTO', 'EMA_DESTINATARIOS', 'EMA_COPIAOCULTA',
         'EMA_CONFIRMACAO', 'EMA_HTML', 'EMA_MENSAGEM', 'EMA_ASSINATURA'].forEach((campo) => formData.set(campo, envio[campo] ?? ''));
        anexosFixos.forEach((arquivo, i) => formData.append('FIXO' + (i + 1), arquivo, arquivo.name));
        vagas.forEach((campo) => { const arquivo = anexos[campo]; if (arquivo) formData.append(campo, arquivo, arquivo.name); });

        setEnviando(true);
        try {
            const response = await Api.post('firenet/emails', formData);
            if (response.data.erro === 'S') throw response;
            PettMensagem.sucesso('Yessss!', response.data.aviso || 'E-mail enviado.');
            onCloseModal(response.data.msg);
        } catch (error) {
            tratarCatch('EmailsEnviar enviar', error, logout);
        }
        setEnviando(false);
    }

    const html = envio.EMA_HTML !== 'N';

    return <>
        <PettModal show={showModal} title={reenvio ? 'Reenviar E-mail ' + envio.EMA_CODIGO : 'Enviar E-mail'} fechar={false} size="lg" position="top">
            <PettTab activeIndex={aba} onTabChange={setAba}>
                <PettTabPanel header="E-mail">
                    <div className="row g-1 mb-1">
                        <PettFieldLoc size="col-lg-2 col-md-3 col-sm-4" label="CONTA" name="EMA_EMAILCONTA" value={envio.EMA_EMAILCONTA} set={setEnvio} keyfilter="int" onClick={() => setShowContasLoc(true)} onBlur={(e) => aplicarConta(e.target.value)} disabled={enviando}/>
                        <PettFieldText size="col-lg-4 col-md-3 col-sm-8" label="REMETENTE" name="EMC_NOME" value={envio.EMC_NOME} readOnly disabled/>
                        <PettFieldLoc size="col-lg-2 col-md-3 col-sm-4" label="VENDEDOR" name="EMA_VENDEDOR" value={envio.EMA_VENDEDOR} set={setEnvio} keyfilter="int" onClick={() => setShowVendedoresLoc(true)} onBlur={(e) => localizar(VENDEDORES, e.target.value, setEnvio, mapaVendedores)} disabled={enviando}/>
                        <PettFieldText size="col-lg-4 col-md-3 col-sm-8" label="NOME VENDEDOR" name="VEN_NOME" value={envio.VEN_NOME} readOnly disabled/>
                    </div>
                    <div className="row g-1 mb-1">
                        <PettFieldLoc size="col-lg-2 col-md-3 col-sm-4" label="CLIENTE" name="EMA_CLIENTE" value={envio.EMA_CLIENTE} set={setEnvio} keyfilter="int" onClick={() => setShowClientesLoc(true)} onBlur={(e) => aplicarCliente(e.target.value)} disabled={enviando}/>
                        <PettFieldText size="col-lg-4 col-md-3 col-sm-8" label="NOME CLIENTE" name="CLI_NOME" value={envio.CLI_NOME} readOnly disabled/>
                        <PettFieldLoc size="col-lg-2 col-md-3 col-sm-4" label="ASSUNTO" name="EMA_ASSUNTO" value={envio.EMA_ASSUNTO} set={setEnvio} keyfilter="int" onClick={() => setShowAssuntosLoc(true)} onBlur={(e) => aplicarAssunto(e.target.value)} disabled={enviando}/>
                        <PettFieldText size="col-lg-4 col-md-3 col-sm-8" label="DESCRIÇÃO ASSUNTO" name="ASS_DESCRICAO" value={envio.ASS_DESCRICAO} readOnly disabled/>
                    </div>
                    <div className="row g-1 mb-1">
                        <PettFieldText size="col-lg-6 col-md-12" label="E-MAILS (SEPARADOS POR VÍRGULA)" name="EMA_DESTINATARIOS" value={envio.EMA_DESTINATARIOS} set={setEnvio} upper={false} disabled={enviando}/>
                        <PettFieldText size="col-lg-4 col-md-8" label="CÓPIA OCULTA" name="EMA_COPIAOCULTA" value={envio.EMA_COPIAOCULTA} set={setEnvio} upper={false} disabled={enviando}/>
                        <PettFieldDrop size="col-lg-1 col-md-2 col-6" label="CONFIRMAÇÃO" name="EMA_CONFIRMACAO" value={envio.EMA_CONFIRMACAO} set={setEnvio} options={selectSimNao} disabled={enviando}/>
                        <PettFieldDrop size="col-lg-1 col-md-2 col-6" label="HTML" name="EMA_HTML" value={envio.EMA_HTML} set={setEnvio} options={selectSimNao} disabled={enviando}/>
                    </div>
                    <PettIf condicional={html}>
                        <PettEditor label="MENSAGEM" name="EMA_MENSAGEM" value={envio.EMA_MENSAGEM ?? ''} set={setEnvio} altura={320} menu={false} disabled={enviando}/>
                    </PettIf>
                    <PettIf condicional={!html}>
                        <div className="row g-1 mb-1">
                            <PettFieldTextArea size="col-12" label="MENSAGEM" name="EMA_MENSAGEM" value={envio.EMA_MENSAGEM ?? ''} set={setEnvio} rows={12} disabled={enviando}/>
                        </div>
                    </PettIf>
                </PettTabPanel>

                <PettTabPanel header="Assinatura">
                    <PettIf condicional={html}>
                        <PettEditor label="ASSINATURA (VAI NO FIM DA MENSAGEM)" name="EMA_ASSINATURA" value={envio.EMA_ASSINATURA ?? ''} set={setEnvio} altura={260} menu={false} disabled={enviando}/>
                    </PettIf>
                    <PettIf condicional={!html}>
                        <div className="row g-1 mb-1">
                            <PettFieldTextArea size="col-12" label="ASSINATURA (VAI NO FIM DA MENSAGEM)" name="EMA_ASSINATURA" value={envio.EMA_ASSINATURA ?? ''} set={setEnvio} rows={8} disabled={enviando}/>
                        </div>
                    </PettIf>
                </PettTabPanel>

                <PettTabPanel header="Anexos">
                    <PettIf condicional={anexosAnteriores.length > 0}>
                        <PettAlert variant="blue" className="mb-3">
                            Anexos do envio anterior: {anexosAnteriores.join(', ')}. Os arquivos não ficam guardados: para mandá-los de novo, selecione-os abaixo.
                        </PettAlert>
                    </PettIf>
                    {anexosFixos.map((arquivo, i) => (
                        <div className="row g-1 mb-1" key={'FIXO' + i}>
                            <PettFieldText size="col-12" label={'ANEXO ' + (i + 1)} name={'FIXO' + i} value={arquivo.name} readOnly disabled/>
                        </div>
                    ))}
                    {vagas.map((campo, i) => (
                        <div className="row g-1 mb-1" key={campo}>
                            <PettFile size="col-12" label={'ANEXO ' + (anexosFixos.length + i + 1)} name={campo} placeholder="Selecione o arquivo" disabled={enviando} onChange={(e) => { const arquivo = e.target.files?.[0] ?? null; setAnexos(prev => ({ ...prev, [campo]: arquivo })); }}/>
                        </div>
                    ))}
                    <div className="small text-muted">Até 3 arquivos, somando no máximo 20 MB.</div>
                </PettTabPanel>
            </PettTab>

            <PettModal.Footer>
                <div className="w-100 d-flex justify-content-end gap-1">
                    <PettButton caption={enviando ? 'Enviando...' : 'Enviar'} icone={enviando ? 'loading_white' : 'paper_plane'} animado={enviando} click={enviar} disabled={enviando}/>
                    <PettButton caption="Cancelar" icone="cancel" click={() => onCloseModal()} disabled={enviando}/>
                </div>
            </PettModal.Footer>
        </PettModal>

        <EmailsContasLoc showModal={showContasLoc} onCloseModal={(data) => { setShowContasLoc(false); if (data.LOC) aplicarConta(data.EMC_CODIGO); }}/>
        <ClientesLoc showModal={showClientesLoc} onCloseModal={(data) => { setShowClientesLoc(false); if (data.LOC) aplicarCliente(data.CLI_CODIGO); }}/>
        <VendedoresLoc showModal={showVendedoresLoc} onCloseModal={(data) => { setShowVendedoresLoc(false); if (data.LOC) setEnvio(prev => ({ ...prev, EMA_VENDEDOR: data.VEN_CODIGO, VEN_NOME: data.VEN_NOME })); }}/>
        <AssuntosLoc showModal={showAssuntosLoc} onCloseModal={(data) => { setShowAssuntosLoc(false); if (data.LOC) aplicarAssunto(data.ASS_CODIGO); }}/>
    </>
}

export default EmailsEnviar;
