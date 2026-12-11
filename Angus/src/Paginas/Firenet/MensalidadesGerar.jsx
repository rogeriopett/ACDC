//Atualizacoes:
//2026.12.01 - Criado a partir do FormMensalidadesGerar do Firenet: pre-visualizacao das mensalidades do mes/ano (op previsualizar
//             de firenet/mensalidades). A geracao das contas a receber/boletos fica para depois.
//2026.12.01 - Gerar (a mensalidade escolhida) e Gerar Todas (op gerar): contas a receber e, opcionalmente, os boletos. Descricao,
//             vencimento e valor podem ser alterados antes de gerar (clique na linha), como no grid do Firenet.
//2026.12.01 - Sem o campo vendedor (como no Firenet): o Phill usa o vendedor do cliente da mensalidade.
//2026.12.01 - Botao Pre-visualizar no rodape, do lado esquerdo.
//2026.12.09 - Avisos no PettAlert do pacote (antes div com as classes alert do Bootstrap).
import { useContext, useState } from 'react';

import { PettAlert } from 'pett-componentes';
import { PettButton } from 'pett-componentes';
import { PettColumn } from 'pett-componentes';
import { PettFieldCheck } from 'pett-componentes';
import { PettFieldDate } from 'pett-componentes';
import { PettFieldDrop } from 'pett-componentes';
import { PettFieldMask } from 'pett-componentes';
import { PettFieldMoney } from 'pett-componentes';
import { PettFieldText } from 'pett-componentes';
import { PettGrid } from 'pett-componentes';
import { PettIf } from 'pett-componentes';
import { PettMensagem } from 'pett-componentes';
import { PettModal } from 'pett-componentes';

import Api from '../../Api';
import { AuthContext } from '../../Contextos/Auth';
import { formatarDataFb, formatarDataStr2, formatarMoeda, formatarMoedaStr, tratarCatch } from '../../Funcoes';

// RadioButton1/RadioButton2 do Firenet (o padrao e com boletos).
const selectModo = [
    { value: 'S', label: 'GERAR CONTAS A RECEBER E BOLETOS' },
    { value: 'N', label: 'GERAR CONTAS A RECEBER' },
];

// mes/ano atual, como no FormCreate do Firenet.
function mesAnoAtual() {
    const hoje = new Date();
    return String(hoje.getMonth() + 1).padStart(2, '0') + '/' + hoje.getFullYear();
}

function MensalidadesGerar(props) {
    const { showModal, onCloseModal } = props;
    const { logout, empresaSelecionada } = useContext(AuthContext);
    const [ filtros, setFiltros ] = useState({ MESANO: mesAnoAtual(), DIAUTIL: true, BOLETO: 'S' });
    const [ mensalidades, setMensalidades ] = useState([]);
    const [ carregando, setCarregando ] = useState(false);
    const [ gerando, setGerando ] = useState(false);
    const [ edicao, setEdicao ] = useState(null); // mensalidade aberta para alterar/gerar.

    const total = mensalidades.reduce((soma, item) => soma + (Number(item.MNS_VALOR) || 0), 0);
    const pendentes = mensalidades.filter((item) => !item.GERADA);
    const ocupado = carregando || gerando;

    async function preVisualizar() {
        const [ mes, ano ] = (filtros.MESANO || '').split('/');
        if (!mes || !ano || ano.length !== 4 || Number(mes) < 1 || Number(mes) > 12) {
            PettMensagem.aviso('Ooops!', 'Informe o mês e o ano!');
            return;
        }
        const formData = new FormData();
        formData.set('op', 'previsualizar');
        formData.set('empresa', empresaSelecionada.value);
        formData.set('MES', mes);
        formData.set('ANO', ano);
        formData.set('DIAUTIL', filtros.DIAUTIL ? 'S' : 'N');
        setCarregando(true);
        try {
            const response = await Api.post('firenet/mensalidades', formData);
            if (response.data.erro === 'S') throw response;
            setMensalidades((response.data.msg ?? []).map((item) => ({ ...item, GERADA: false, SITUACAO: '' })));
        } catch (error) {
            setMensalidades([]);
            tratarCatch('MensalidadesGerar previsualizar', error, logout);
        }
        setCarregando(false);
    }

    // op gerar: uma (Gerar) ou varias (Gerar Todas). Cada mensalidade volta com o seu resultado.
    async function gerar(lista) {
        if (lista.length === 0) {
            PettMensagem.aviso('Ooops!', 'Nenhuma mensalidade para gerar. Utilize a função pré-visualizar antes.');
            return false;
        }
        const pergunta = lista.length === 1
            ? 'Deseja gerar a mensalidade para ' + lista[0].CLI_NOME + '?'
            : 'Deseja gerar as ' + lista.length + ' mensalidades?';
        const confirmou = await PettMensagem.confirmar('Gerar mensalidades', pergunta);
        if (!confirmou) return false;

        const formData = new FormData();
        formData.set('op', 'gerar');
        formData.set('empresa', empresaSelecionada.value);
        formData.set('BOLETO', filtros.BOLETO);
        formData.set('MENSALIDADES', JSON.stringify(lista.map((item) => ({
            MNS_CODIGO: item.MNS_CODIGO,
            MNS_DESCRICAO: item.MNS_DESCRICAO,
            MNS_VENCIMENTO: formatarDataFb(item.MNS_VENCIMENTO),
            MNS_VALOR: Number(item.MNS_VALOR) || 0,
        }))));
        setGerando(true);
        let gerou = false;
        try {
            const response = await Api.post('firenet/mensalidades', formData);
            if (response.data.erro === 'S') throw response;
            const resultados = response.data.msg ?? [];
            // marca as geradas; com conta a receber criada (mesmo se o boleto falhou) a linha nao pode ser gerada de novo.
            setMensalidades(prev => prev.map((item) => {
                const resultado = resultados.find((r) => r.MNS_CODIGO === item.MNS_CODIGO && lista.some((l) => l.MNS_SEQUENCIA === item.MNS_SEQUENCIA));
                if (!resultado) return item;
                return { ...item, GERADA: resultado.REE_CODIGO > 0, SITUACAO: resultado.MENSAGEM, ERRO: resultado.SITUACAO !== 'OK' };
            }));
            const erros = resultados.filter((r) => r.SITUACAO !== 'OK');
            if (erros.length === 0) {
                PettMensagem.sucesso('Yessss!', lista.length === 1 ? 'Mensalidade gerada!' : 'Mensalidades geradas!');
            } else {
                PettMensagem.aviso('Atenção', (resultados.length - erros.length) + ' gerada(s) e ' + erros.length + ' com erro. Veja a coluna Situação.');
            }
            gerou = true;
        } catch (error) {
            tratarCatch('MensalidadesGerar gerar', error, logout);
        }
        setGerando(false);
        return gerou;
    }

    function abrirEdicao(item) {
        if (ocupado) return;
        setEdicao({ ...item });
    }

    function salvarEdicao() {
        if (!edicao.MNS_DESCRICAO?.trim()) { PettMensagem.aviso('Ooops!', 'Informe a descrição.'); return null; }
        if (!formatarDataFb(edicao.MNS_VENCIMENTO)) { PettMensagem.aviso('Ooops!', 'Informe a data de vencimento.'); return null; }
        if (!(Number(edicao.MNS_VALOR) > 0)) { PettMensagem.aviso('Ooops!', 'O valor deve ser maior que zero.'); return null; }
        const alterada = { ...edicao, MNS_DESCRICAO: edicao.MNS_DESCRICAO.toUpperCase(), MNS_VENCIMENTO: formatarDataFb(edicao.MNS_VENCIMENTO) };
        setMensalidades(prev => prev.map((item) => item.MNS_SEQUENCIA === alterada.MNS_SEQUENCIA ? alterada : item));
        return alterada;
    }

    async function gerarEdicao() {
        const alterada = salvarEdicao();
        if (!alterada) return;
        if (await gerar([alterada])) setEdicao(null);
    }

    const bodySituacao = (rowData) => (
        <span className={rowData.ERRO ? 'text-danger' : (rowData.GERADA ? 'text-success' : '')}>{rowData.SITUACAO}</span>
    );

    return <>
        <PettModal show={showModal} title="Mensalidades - Gerar Contas a Receber e Boletos" fechar={false} size="lg" position="top">
            <div className="row g-1 mb-1 align-items-end">
                <PettFieldMask size="col-lg-2 col-md-3 col-sm-12" label="MÊS/ANO" name="MESANO" mask="99/9999" value={filtros.MESANO} set={setFiltros} disabled={ocupado}/>
                <PettFieldDrop size="col-lg-10 col-md-9 col-sm-12" label="GERAR" name="BOLETO" value={filtros.BOLETO} set={setFiltros} options={selectModo} disabled={ocupado}/>
                <PettFieldCheck size="col-12" label="Não gerar vencimento em fim de semana." name="DIAUTIL" value={filtros.DIAUTIL} set={setFiltros} disabled={ocupado}/>
            </div>
            <div className="row g-1 mb-4">
            </div>

            <PettGrid listagem={mensalidades} rowSelect={abrirEdicao} scrollHeight="45vh" emptyMessage={carregando ? 'Pesquisando...' : 'Utilize a função pré-visualizar.'}>
                {/* <PettColumn field="MNS_SEQUENCIA" header="#" align="center" alignHeader="center"></PettColumn> */}
                <PettColumn field="MNS_CODIGO" header="Código" sortable></PettColumn>
                <PettColumn field="MNS_VENCIMENTO" header="Vencimento" body={(rowData) => formatarDataStr2(rowData,'MNS_VENCIMENTO')} sortable align="center" alignHeader="center"></PettColumn>
                <PettColumn field="MNS_VALOR" header="Valor" body={(rowData) => formatarMoeda(rowData,'MNS_VALOR')} sortable align="right" alignHeader="right"></PettColumn>
                <PettColumn field="MNS_CLIENTE" header="Cód. Cliente" sortable></PettColumn>
                <PettColumn field="CLI_NOME" header="Cliente" sortable></PettColumn>
                <PettColumn field="MNS_DESCRICAO" header="Descrição" sortable></PettColumn>
                <PettColumn field="SITUACAO" header="Situação" body={bodySituacao}></PettColumn>
                <PettColumn field="MNS_CONTA" header="Cód. Conta" sortable></PettColumn>
                <PettColumn field="CON_NOME" header="Conta" sortable></PettColumn>
                <PettColumn field="MNS_RECEITA" header="Cód. Rec." sortable></PettColumn>
                <PettColumn field="REC_DESCRICAO" header="Receita" sortable></PettColumn>
                <PettColumn field="MNS_TIPODOCTO" header="Tipo Docto" sortable></PettColumn>
            </PettGrid>

            <div className="d-flex justify-content-between mt-2">
                <span>{mensalidades.length} mensalidade(s), {pendentes.length} a gerar. Clique numa linha para alterar ou gerar só ela.</span>
                <strong>Valor Total: {formatarMoedaStr(total)}</strong>
            </div>

            <PettModal.Footer>
                <div className="w-100 d-flex gap-1">
                    <PettButton caption={carregando ? 'Pesquisando...' : 'Pré-visualizar'} icone={carregando ? 'loading_white' : 'eye'} animado={carregando} click={preVisualizar} disabled={ocupado}/>
                    <div className="flex-grow-1"></div>
                    <PettButton caption={gerando ? 'Gerando...' : 'Gerar Todas'} icone={gerando ? 'loading_white' : 'checkmark'} animado={gerando} click={() => gerar(pendentes)} disabled={ocupado || pendentes.length === 0}/>
                    <PettButton caption="Fechar" icone="cancel" click={() => onCloseModal()} disabled={ocupado}/>
                </div>
            </PettModal.Footer>
        </PettModal>

        <PettIf condicional={edicao !== null}>
            <PettModal show={edicao !== null} title={'Mensalidade ' + (edicao?.MNS_CODIGO ?? '') + ' - ' + (edicao?.CLI_NOME ?? '')} fechar={false} size="md">
                <PettIf condicional={edicao?.GERADA === true}>
                    <PettAlert variant="blue" className="mb-3">Esta mensalidade já foi gerada: {edicao?.SITUACAO}</PettAlert>
                </PettIf>
                <div className="row g-1 mb-1">
                    <PettFieldText size="col-12" label="DESCRIÇÃO" name="MNS_DESCRICAO" value={edicao?.MNS_DESCRICAO ?? ''} set={setEdicao} upper disabled={edicao?.GERADA || gerando}/>
                </div>
                <div className="row g-1 mb-1">
                    <PettFieldDate size="col-6" label="DT. VENCIMENTO" name="MNS_VENCIMENTO" value={edicao?.MNS_VENCIMENTO ?? ''} set={setEdicao} disabled={edicao?.GERADA || gerando}/>
                    <PettFieldMoney size="col-6" label="VALOR" name="MNS_VALOR" value={edicao?.MNS_VALOR ?? 0} set={setEdicao} disabled={edicao?.GERADA || gerando}/>
                </div>
                <PettModal.Footer>
                    <div className="w-100 d-flex justify-content-end gap-1">
                        <PettButton caption={gerando ? 'Gerando...' : 'Gerar'} icone={gerando ? 'loading_white' : 'checkmark'} animado={gerando} click={gerarEdicao} condicional={!edicao?.GERADA} disabled={gerando}/>
                        <PettButton caption="Salvar" icone="pencil" click={() => { if (salvarEdicao()) setEdicao(null); }} condicional={!edicao?.GERADA} disabled={gerando}/>
                        <PettButton caption="Fechar" icone="cancel" click={() => setEdicao(null)} disabled={gerando}/>
                    </div>
                </PettModal.Footer>
            </PettModal>
        </PettIf>
    </>
}

export default MensalidadesGerar;
