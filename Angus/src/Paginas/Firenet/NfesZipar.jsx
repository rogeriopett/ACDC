//Atualizacoes:
//2026.12.03 - Criado: ZIP dos XMLs das NF-e do mes (Zipar arquivos XML do FormNfe/FormZiparDFE do Firenet, so a parte das NF-e).
import { useContext, useState } from 'react';

import { PettButton } from 'pett-componentes';
import { PettFieldDrop } from 'pett-componentes';
import { PettFieldText } from 'pett-componentes';
import { PettMensagem } from 'pett-componentes';
import { PettModal } from 'pett-componentes';

import Api from '../../Api';
import { AuthContext } from '../../Contextos/Auth';
import { selectMeses } from '../../Combox';
import { baixarBase64, tratarCatch } from '../../Funcoes';

// props: showModal, onCloseModal().
function NfesZipar(props) {
    const { showModal, onCloseModal } = props;
    const { logout, empresaSelecionada } = useContext(AuthContext);
    const [ periodo, setPeriodo ] = useState({ MES: String(new Date().getMonth() + 1), ANO: String(new Date().getFullYear()) });
    const [ gerando, setGerando ] = useState(false);

    async function gerar() {
        setGerando(true);
        PettMensagem.carregando('Processando...', 'Gerando o ZIP dos XMLs do mês...');
        try {
            const formData = new FormData();
            formData.set('op', 'zipperiodo');
            formData.set('empresa', empresaSelecionada.value);
            formData.set('MES', periodo.MES);
            formData.set('ANO', periodo.ANO);
            const response = await Api.post('firenet/nfes', formData);
            if (response.data.erro === 'S') throw response;
            PettMensagem.fechar();
            baixarBase64(response.data.msg.ARQUIVO, response.data.msg.NOME, 'application/zip');
            PettMensagem.sucesso('Yessss!', response.data.msg.QUANTIDADE + ' arquivo(s) no ZIP.');
            onCloseModal();
        } catch (error) {
            PettMensagem.fechar();
            tratarCatch('NfesZipar zipperiodo', error, logout);
        }
        setGerando(false);
    }

    return (
        <PettModal show={showModal} title="Zipar os XMLs das NF-e do mês" fechar={false} size="sm">
            <div className="row g-1">
                <PettFieldDrop size="col-7" label="MÊS" name="MES" value={periodo.MES} set={setPeriodo} options={selectMeses}/>
                <PettFieldText size="col-5" label="ANO" name="ANO" value={periodo.ANO} set={setPeriodo} keyfilter="int" length="4"/>
            </div>
            <div className="small mt-2">Inclui as NF-e autorizadas e os XMLs de cancelamento, carta de correção e inutilização.</div>

            <PettModal.Footer>
                <div className="w-100 d-flex justify-content-end gap-1">
                    <PettButton caption="Gerar" icone="checkmark" click={gerar} disabled={gerando}/>
                    <PettButton caption="Cancelar" icone="cancel" click={() => onCloseModal()} disabled={gerando}/>
                </div>
            </PettModal.Footer>
        </PettModal>
    );
}

export default NfesZipar;
