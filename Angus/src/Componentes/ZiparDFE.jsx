//Atualizacoes:
//2026.12.07 - Criado: ZIP dos XMLs do mes dos documentos fiscais (FormZiparDFE do Firenet), a mesma tela para NF-e, NFC-e, NFS-e, CT-e
//             e MDF-e. Substitui o NfesZipar.jsx (que so tinha as NF-e).
import { useContext, useEffect, useState } from 'react';

import { PettButton } from 'pett-componentes';
import { PettFieldCheck } from 'pett-componentes';
import { PettFieldDrop } from 'pett-componentes';
import { PettFieldText } from 'pett-componentes';
import { PettMensagem } from 'pett-componentes';
import { PettModal } from 'pett-componentes';

import Api from '../Api';
import { AuthContext } from '../Contextos/Auth';
import { selectMeses } from '../Combox';
import { baixarBase64, tratarCatch } from '../Funcoes';

const TIPOS = [
    { name: 'NFE', label: 'Incluir NF-e' },
    { name: 'NFCE', label: 'Incluir NFC-e' },
    { name: 'NFSE', label: 'Incluir NFS-e' },
    { name: 'CTE', label: 'Incluir CT-e' },
    { name: 'MDFE', label: 'Incluir MDF-e' },
];

// props: showModal, onCloseModal(), endpoint (rota da tela, ex.: 'firenet/nfes'), op (padrao 'zipperiodo') e
// tipo (o documento da tela, que ja vem marcado: NFE, NFCE, NFSE, CTE ou MDFE).
function ZiparDFE(props) {
    const { showModal, onCloseModal, endpoint, op = 'zipperiodo', tipo } = props;
    const { logout, empresaSelecionada } = useContext(AuthContext);
    const [ filtros, setFiltros ] = useState({});
    const [ gerando, setGerando ] = useState(false);

    useEffect(() => {
        if (!showModal) return;
        const hoje = new Date();
        const inicial = { MES: String(hoje.getMonth() + 1), ANO: String(hoje.getFullYear()) };
        TIPOS.forEach(t => inicial[t.name] = t.name === tipo);
        setFiltros(inicial);
    }, [showModal, tipo]);

    async function gerar() {
        if (!TIPOS.some(t => filtros[t.name])) {
            PettMensagem.aviso('Ooops!', 'Selecione pelo menos um tipo de arquivo a ser incluído.');
            return;
        }
        setGerando(true);
        PettMensagem.carregando('Processando...', 'Gerando o ZIP dos XMLs do mês...');
        try {
            const formData = new FormData();
            formData.set('op', op);
            formData.set('empresa', empresaSelecionada.value);
            formData.set('MES', filtros.MES);
            formData.set('ANO', filtros.ANO);
            TIPOS.forEach(t => formData.set(t.name, filtros[t.name] ? 'S' : 'N'));
            const response = await Api.post(endpoint, formData);
            if (response.data.erro === 'S') throw response;
            const r = response.data.msg;
            PettMensagem.fechar();
            baixarBase64(r.ARQUIVO, r.NOME, 'application/zip');
            const detalhes = (r.TIPOS ?? []).map(t => t.TIPO + ': ' + t.QUANTIDADE).join(' | ');
            PettMensagem.sucesso('Arquivo criado com sucesso.', r.QUANTIDADE + ' arquivo(s) no ZIP (' + detalhes + ').');
            onCloseModal();
        } catch (error) {
            PettMensagem.fechar();
            tratarCatch('ZiparDFE ' + op, error, logout);
        }
        setGerando(false);
    }

    return (
        <PettModal show={showModal} title="Zipar documentos fiscais eletrônicos" fechar={false} size="sm">
            <div className="row g-1 mb-1">
                <PettFieldDrop size="col-7" label="MÊS" name="MES" value={filtros.MES} set={setFiltros} options={selectMeses}/>
                <PettFieldText size="col-5" label="ANO" name="ANO" value={filtros.ANO} set={setFiltros} keyfilter="int" length="4"/>
            </div>
            <div className="small mt-2 mb-1">Tipos de arquivos:</div>
            <div className="row g-1">
                {TIPOS.map(t => (
                    <PettFieldCheck key={t.name} size="col-12" label={t.label} name={t.name} value={!!filtros[t.name]} set={setFiltros} disabled={gerando}/>
                ))}
            </div>

            <PettModal.Footer>
                <div className="w-100 d-flex justify-content-end gap-1">
                    <PettButton caption="Gerar Arquivo" icone="checkmark" click={gerar} disabled={gerando}/>
                    <PettButton caption="Cancelar" icone="cancel" click={() => onCloseModal()} disabled={gerando}/>
                </div>
            </PettModal.Footer>
        </PettModal>
    );
}

export default ZiparDFE;
