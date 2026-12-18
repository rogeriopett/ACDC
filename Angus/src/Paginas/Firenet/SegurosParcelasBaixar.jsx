//Atualizacoes:
//2026.12.18 - Criado a partir do FormSegurosParcelasBaixar do Firenet (ops parcelas e baixarparcelas de firenet/seguros): filtro das
//             parcelas, marcacao pelo PettSwitch e a baixa (data de pagamento ou de recebimento + status) nas marcadas.
import { useContext, useEffect, useState } from 'react';

import { PettButton } from 'pett-componentes';
import { PettColumn } from 'pett-componentes';
import { PettFieldDate } from 'pett-componentes';
import { PettFieldDrop } from 'pett-componentes';
import { PettFieldLoc } from 'pett-componentes';
import { PettFieldText } from 'pett-componentes';
import { PettGrid } from 'pett-componentes';
import { PettMensagem } from 'pett-componentes';
import { PettModal } from 'pett-componentes';
import { PettSwitch } from 'pett-componentes';

import Api from '../../Api';
import { AuthContext } from '../../Contextos/Auth';
import { useLocalizar, VENDEDORES } from '../../Hooks/useLocalizar';
import VendedoresLoc from '../../Componentes/Localizadores/VendedoresLoc';
import { selectStatusSeguro, selectStatusTurma } from '../../Combox';
import { formatarDataFb, formatarDataStr2, formatarMoeda, primeiroDiaMes, tratarCatch, ultimoDiaMes } from '../../Funcoes';

const mapaVendedores = { SEG_VENDEDOR: 'VEN_CODIGO', VEN_NOME: 'VEN_NOME' };

// ComboBox3 do Firenet: data da parcela usada no periodo.
const selectDataParcela = [
    { value: 'VENCIMENTO', label: 'VENCIMENTO' },
    { value: 'PAGAMENTO', label: 'PAGAMENTO' },
    { value: 'RECEBIMENTO', label: 'RECEBIMENTO' },
];

// ComboBox1 do Firenet: a data que a baixa grava.
const selectCampoBaixa = [
    { value: 'PAGAMENTO', label: 'DATA DE PAGAMENTO' },
    { value: 'RECEBIMENTO', label: 'DATA DE RECEBIMENTO' },
];

const statusParcelas = [{ value: '', label: 'TODAS' }, ...selectStatusTurma];
const statusSeguros = [{ value: '', label: 'TODOS' }, ...selectStatusSeguro];

const filtrosIniciais = () => ({
    DATA: 'VENCIMENTO',
    DATAINICIAL: formatarDataFb(primeiroDiaMes()),
    DATAFINAL: formatarDataFb(ultimoDiaMes()),
    SGP_STATUS: 'A',
    SEG_STATUS: '',
    SEG_VENDEDOR: '',
    VEN_NOME: '',
});

function SegurosParcelasBaixar(props) {
    const { showModal, onCloseModal } = props;
    const { logout, empresaSelecionada } = useContext(AuthContext);
    const { localizar, selecionar } = useLocalizar();
    const [ showVendedoresLoc, setShowVendedoresLoc ] = useState(false);
    const [ filtros, setFiltros ] = useState(filtrosIniciais);
    const [ parcelas, setParcelas ] = useState([]);
    const [ totais, setTotais ] = useState({});
    const [ marcados, setMarcados ] = useState([]);
    const [ carregando, setCarregando ] = useState(false);
    const [ baixa, setBaixa ] = useState({ CAMPO: 'PAGAMENTO', DATA: formatarDataFb(new Date()), SGP_STATUS: 'B' });
    const [ alterou, setAlterou ] = useState(false);

    useEffect(() => {
        if (showModal) { setAlterou(false); pesquisar(); }
        //eslint-disable-next-line
    }, [showModal]);

    function dadosBase(op, campos = {}) {
        const formData = new FormData();
        formData.set('op', op);
        formData.set('empresa', empresaSelecionada.value);
        Object.keys(campos).forEach((key) => formData.set(key, campos[key] ?? ''));
        return formData;
    }

    async function pesquisar() {
        setCarregando(true);
        try {
            const response = await Api.post('firenet/seguros', dadosBase('parcelas', {
                DATA: filtros.DATA,
                DATAINICIAL: formatarDataFb(filtros.DATAINICIAL),
                DATAFINAL: formatarDataFb(filtros.DATAFINAL),
                SGP_STATUS: filtros.SGP_STATUS,
                SEG_STATUS: filtros.SEG_STATUS,
                SEG_VENDEDOR: filtros.SEG_VENDEDOR,
            }));
            if (response.data.erro === 'S') throw response;
            setParcelas(response.data.msg ?? []);
            setTotais(response.data.TOTAIS ?? {});
            setMarcados([]);
        } catch (error) {
            setParcelas([]);
            setTotais({});
            tratarCatch('SegurosParcelasBaixar parcelas', error, logout);
        }
        setCarregando(false);
    }

    const marcar = (codigo, valor) => setMarcados(prev => valor ? [...prev.filter(c => c !== codigo), codigo] : prev.filter(c => c !== codigo));
    const marcarTodos = () => setMarcados(parcelas.map(p => p.SGP_CODIGO));
    const desmarcarTodos = () => setMarcados([]);

    async function baixar() {
        if (marcados.length === 0) { PettMensagem.aviso('Ooops!', 'Nenhuma parcela selecionada.'); return; }
        const campo = selectCampoBaixa.find((c) => c.value === baixa.CAMPO)?.label.toLowerCase();
        const status = baixa.SGP_STATUS === 'B' ? 'BAIXADA' : 'ABERTA';
        if (!await PettMensagem.confirmar('Baixar parcelas', `Gravar a ${campo} e o status ${status} em ${marcados.length} parcela(s)?`)) return;
        try {
            PettMensagem.carregando('Processando...', 'Aguarde...');
            const response = await Api.post('firenet/seguros', dadosBase('baixarparcelas', {
                CODIGOS: marcados.join(','),
                CAMPO: baixa.CAMPO,
                DATA: formatarDataFb(baixa.DATA),
                SGP_STATUS: baixa.SGP_STATUS,
            }));
            PettMensagem.fechar();
            if (response.data.erro === 'S') throw response;
            setAlterou(true);
            PettMensagem.sucesso('Baixar parcelas', response.data.msg);
            pesquisar();
        } catch (error) {
            PettMensagem.fechar();
            tratarCatch('SegurosParcelasBaixar baixar', error, logout);
        }
    }

    // o clique no switch nao chega na linha.
    const bodyMarcar = (r) => (
        <div className="d-flex justify-content-center" onClick={(e) => e.stopPropagation()}>
            <PettSwitch checked={marcados.includes(r.SGP_CODIGO)} onChange={(e) => marcar(r.SGP_CODIGO, e.value === true)}/>
        </div>
    );

    const textoStatusSeguro = (r) => selectStatusSeguro.find((s) => s.value === r.SEG_STATUS)?.label ?? r.SEG_STATUS;

    return <>
        <PettModal show={showModal} size="xl" position="top" title="Baixar Parcelas dos Seguros" onHide={() => onCloseModal(alterou)}>
            <div className="row g-1 mb-1">
                <PettFieldDrop size="col-lg-2 col-md-4 col-sm-6" label="DATA DA PARCELA" name="DATA" value={filtros.DATA} set={setFiltros} options={selectDataParcela}/>
                <PettFieldDate size="col-lg-2 col-md-4 col-sm-6" label="DE" name="DATAINICIAL" value={filtros.DATAINICIAL} set={setFiltros}/>
                <PettFieldDate size="col-lg-2 col-md-4 col-sm-6" label="ATÉ" name="DATAFINAL" value={filtros.DATAFINAL} set={setFiltros}/>
                <PettFieldDrop size="col-lg-2 col-md-4 col-sm-6" label="STATUS PARCELA" name="SGP_STATUS" value={filtros.SGP_STATUS} set={setFiltros} options={statusParcelas}/>
                <PettFieldDrop size="col-lg-2 col-md-4 col-sm-6" label="STATUS SEGURO" name="SEG_STATUS" value={filtros.SEG_STATUS} set={setFiltros} options={statusSeguros}/>
            </div>
            <div className="row g-1 mb-1">
                <PettFieldLoc size="col-lg-2 col-md-4 col-sm-4" label="VENDEDOR" name="SEG_VENDEDOR" value={filtros.SEG_VENDEDOR} set={setFiltros} keyfilter="int" onClick={() => setShowVendedoresLoc(true)} onBlur={(e) => localizar(VENDEDORES, e.target.value, setFiltros, mapaVendedores)}/>
                <PettFieldText size="col-lg-4 col-md-8 col-sm-8" label="NOME VENDEDOR" name="VEN_NOME" value={filtros.VEN_NOME} readOnly disabled/>
            </div>
            <div className="box shadow-sm mb-2">
                <PettButton caption="Pesquisar" icone="search" click={pesquisar} disabled={carregando}/>
                <PettButton caption="Marcar todas" icone="done_color" click={marcarTodos} disabled={parcelas.length === 0}/>
                <PettButton caption="Desmarcar" icone="reset" click={desmarcarTodos} disabled={marcados.length === 0}/>
            </div>

            <PettGrid listagem={parcelas} scrollHeight="45vh" emptyMessage={carregando ? 'Pesquisando...' : 'Nenhuma parcela.'}>
                <PettColumn header="" body={bodyMarcar} align="center" width={45} resizable={false}></PettColumn>
                <PettColumn field="SGP_SEGURO" header="Seguro"></PettColumn>
                <PettColumn field="SGP_PARCELA" header="Parcela" align="center" alignHeader="center"></PettColumn>
                <PettColumn field="CLI_NOME" header="Cliente"></PettColumn>
                <PettColumn field="SEG_APOLICE" header="Apólice"></PettColumn>
                <PettColumn field="VEN_NOME" header="Vendedor"></PettColumn>
                <PettColumn field="SGP_DTVENCIMENTO" header="Vencimento" body={(r) => formatarDataStr2(r,'SGP_DTVENCIMENTO')} align="center" alignHeader="center"></PettColumn>
                <PettColumn field="SGP_DTPAGAMENTO" header="Pagamento" body={(r) => formatarDataStr2(r,'SGP_DTPAGAMENTO')} align="center" alignHeader="center"></PettColumn>
                <PettColumn field="SGP_DTRECEBIMENTO" header="Recebimento" body={(r) => formatarDataStr2(r,'SGP_DTRECEBIMENTO')} align="center" alignHeader="center"></PettColumn>
                <PettColumn field="SGP_VALOR" header="Valor" body={(r) => formatarMoeda(r,'SGP_VALOR')} align="right" alignHeader="right"></PettColumn>
                <PettColumn field="SGP_COMISSAO" header="Com. Corretora" body={(r) => formatarMoeda(r,'SGP_COMISSAO')} align="right" alignHeader="right"></PettColumn>
                <PettColumn field="SGP_COMISSAOVENDEDOR" header="Com. Vendedor" body={(r) => formatarMoeda(r,'SGP_COMISSAOVENDEDOR')} align="right" alignHeader="right"></PettColumn>
                <PettColumn field="SGP_STATUS" header="Status" body={(r) => r.SGP_STATUS==='B' ? 'BAIXADA' : 'ABERTA'} align="center" alignHeader="center"></PettColumn>
                <PettColumn field="SEG_STATUS" header="Seguro" body={textoStatusSeguro} align="center" alignHeader="center"></PettColumn>
            </PettGrid>

            <div className="row g-1 mt-2 mb-1">
                <PettFieldText size="col-lg-2 col-md-4 col-sm-4" label="PARCELAS" name="QTDE" value={`${parcelas.length} (${marcados.length} marcadas)`} readOnly disabled/>
                <PettFieldText size="col-lg-2 col-md-4 col-sm-4" label="TOTAL VALOR" name="TOTALVALOR" value={formatarMoeda(totais,'VALOR')} readOnly disabled/>
                <PettFieldText size="col-lg-2 col-md-4 col-sm-4" label="TOTAL COM. CORRETORA" name="TOTALCOMISSAO" value={formatarMoeda(totais,'COMISSAO')} readOnly disabled/>
                <PettFieldText size="col-lg-2 col-md-4 col-sm-4" label="TOTAL COM. VENDEDOR" name="TOTALCOMISSAOVENDEDOR" value={formatarMoeda(totais,'COMISSAOVENDEDOR')} readOnly disabled/>
            </div>
            <div className="row g-1 mb-1">
                <PettFieldDrop size="col-lg-3 col-md-4 col-sm-6" label="GRAVAR A" name="CAMPO" value={baixa.CAMPO} set={setBaixa} options={selectCampoBaixa}/>
                <PettFieldDate size="col-lg-2 col-md-4 col-sm-6" label="DATA" name="DATA" value={baixa.DATA} set={setBaixa}/>
                <PettFieldDrop size="col-lg-2 col-md-4 col-sm-6" label="STATUS DA PARCELA" name="SGP_STATUS" value={baixa.SGP_STATUS} set={setBaixa} options={selectStatusTurma}/>
            </div>

            <PettModal.Footer>
                <PettButton caption="Baixar Marcadas" icone="checkmark" click={baixar} disabled={marcados.length === 0}/>
                <PettButton caption="Fechar" icone="cancel" click={() => onCloseModal(alterou)}/>
            </PettModal.Footer>
        </PettModal>

        <VendedoresLoc showModal={showVendedoresLoc} onCloseModal={(data) => { selecionar(data, setFiltros, mapaVendedores); setShowVendedoresLoc(false); }}/>
    </>
}

export default SegurosParcelasBaixar;
