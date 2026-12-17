//Atualizacoes:
//2026.12.15 - Criado: localizador de NFC-e (FormNfceLoc do Firenet), pelo listar de firenet/nfces. Abre com as NFC-e do mes; filtros de
//             periodo da emissao, numero, cliente (codigo e nome) e status. Usado na reimpressao do CaixaNfce.
//2026.12.17 - Coluna Hora sem os milissegundos (hh:mm:ss, formatarHora).
import { useContext, useEffect, useState } from 'react';

import { PettBadge } from 'pett-componentes';
import { PettButton } from 'pett-componentes';
import { PettColumn } from 'pett-componentes';
import { PettFieldDate } from 'pett-componentes';
import { PettFieldDrop } from 'pett-componentes';
import { PettFieldText } from 'pett-componentes';
import { PettGrid } from 'pett-componentes';
import { PettModal } from 'pett-componentes';

import { AuthContext } from '../../Contextos/Auth';
import { useListagem } from '../../Hooks/useListagem';
import Sentinela from '../Sentinela';
import { formatarDataFb, formatarDataStr2, formatarHora, formatarMoeda, primeiroDiaMes, ultimoDiaMes } from '../../Funcoes';

const selectStatus = [
    { value: 'T', label: 'TODAS' },
    { value: 'A', label: 'ABERTAS' },
    { value: 'F', label: 'FINALIZADAS' },
    { value: 'C', label: 'CANCELADAS' },
    { value: 'I', label: 'INUTILIZADAS' },
];

const statusNfce = {
    A: { rotulo: 'ABERTA', cor: 'blue' },
    F: { rotulo: 'FINALIZADA', cor: 'green' },
    C: { rotulo: 'CANCELADA', cor: 'red' },
    I: { rotulo: 'INUTILIZADA', cor: 'orange' },
};

const badgeStatus = (r) => {
    const s = statusNfce[r.NFC_STATUS];
    return s ? <PettBadge variant={s.cor} contador={false}>{s.rotulo}</PettBadge> : (r.NFC_STATUS ?? '');
};

// o mes atual e calculado na hora (a tela do caixa pode ficar aberta de um dia para o outro).
const pesquisaVazia = () => ({
    datainicial: formatarDataFb(primeiroDiaMes()),
    datafinal: formatarDataFb(ultimoDiaMes()),
    NFC_CODIGO: '',
    NFC_CLIENTE: '',
    NFC_NOME: '',
    NFC_STATUS: 'T',
});

const filtros = (pesquisa) => ({ ...pesquisa, datainicial: formatarDataFb(pesquisa.datainicial), datafinal: formatarDataFb(pesquisa.datafinal) });

function NfcesLoc(props) {
    const { logout } = useContext(AuthContext);
    const { listagem, carregando, carregarMais, final, listar, erro } = useListagem('firenet/nfces', 'NfcesLoc listar', logout);
    const [ pesquisa, setPesquisa ] = useState(pesquisaVazia);

    const hPesquisar = () => { listar(filtros(pesquisa), true); };

    useEffect(() => {
        // lista so quando o modal abre, sempre com o mes atual.
        if (props.showModal) {
            const inicial = pesquisaVazia();
            setPesquisa(inicial);
            listar(filtros(inicial), true);
        }
        //eslint-disable-next-line
    },[props.showModal]);

    function reset() {
        const inicial = pesquisaVazia();
        setPesquisa(inicial);
        listar(filtros(inicial), true);
    }

    const localizarKeyDown = (e) => {
        if (e.keyCode === 13) hPesquisar();
    };

    function cancelar() {
        props.onCloseModal({ LOC: false });
    }

    function selecionar(item) {
        props.onCloseModal({ LOC: true, ...item });
    }

    return <>
        <PettModal show={props.showModal} size="lg" position="top" title={props.titulo ?? 'Localizar NFC-e...'} onHide={cancelar}>
            <div className="row g-1 mb-1">
                <PettFieldDate size="col-lg-2 col-md-3 col-sm-6" label="EMISSÃO INICIAL" name="datainicial" value={pesquisa.datainicial} set={setPesquisa}/>
                <PettFieldDate size="col-lg-2 col-md-3 col-sm-6" label="EMISSÃO FINAL" name="datafinal" value={pesquisa.datafinal} set={setPesquisa}/>
                <PettFieldText size="col-lg-2 col-md-3 col-sm-6" label="NÚMERO" name="NFC_CODIGO" value={pesquisa.NFC_CODIGO} set={setPesquisa} onKeyDown={localizarKeyDown} keyfilter="int"/>
                <PettFieldDrop size="col-lg-2 col-md-3 col-sm-6" label="STATUS" name="NFC_STATUS" value={pesquisa.NFC_STATUS} options={selectStatus} set={setPesquisa}/>
                <PettFieldText size="col-lg-1 col-md-3 col-sm-4" label="CLIENTE" name="NFC_CLIENTE" value={pesquisa.NFC_CLIENTE} set={setPesquisa} onKeyDown={localizarKeyDown} keyfilter="int"/>
                <PettFieldText size="col-lg-3 col-md-9 col-sm-8" label="NOME DO CLIENTE" name="NFC_NOME" value={pesquisa.NFC_NOME} set={setPesquisa} onKeyDown={localizarKeyDown}/>
            </div>
            <div className="small mb-2">Com o número, o período não é considerado.</div>
            <div className="box shadow-sm">
                <PettButton caption="Filtrar" icone="search" click={hPesquisar}/>
                <PettButton caption="Limpar" icone="reset" click={reset}/>
            </div>

            <PettGrid className="mt-4" listagem={listagem} rowSelect={selecionar}>
                <PettColumn field="NFC_CODIGO" header="Número" sortable></PettColumn>
                <PettColumn field="NFC_DTEMISSAO" header="Emissão" body={(r) => formatarDataStr2(r, 'NFC_DTEMISSAO')} sortable></PettColumn>
                <PettColumn field="NFC_HRCADASTRO" header="Hora" body={(r) => formatarHora(r.NFC_HRCADASTRO)}></PettColumn>
                <PettColumn field="NFC_CLIENTE" header="Cliente" sortable></PettColumn>
                <PettColumn field="NFC_NOME" header="Nome" sortable></PettColumn>
                <PettColumn field="NFC_STATUS" header="Status" body={badgeStatus} align="center" alignHeader="center"></PettColumn>
                <PettColumn field="NFC_VALORTOTAL" header="Valor Total" body={(r) => formatarMoeda(r, 'NFC_VALORTOTAL')} align="right" alignHeader="right"></PettColumn>
            </PettGrid>
            <Sentinela onIntersect={() => carregarMais('listar', filtros(pesquisa))} carregando={carregando} final={final} length={listagem.length} erro={erro}/>

            <PettModal.Footer>
                <PettButton caption="Cancelar" icone="cancel" click={cancelar}/>
            </PettModal.Footer>
        </PettModal>
    </>
}

export default NfcesLoc;
