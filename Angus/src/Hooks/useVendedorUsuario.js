//Atualizacoes:
//2026.12.02 - Criado: vendedor do usuario logado na empresa selecionada (USUEMP.USE_VENDEDOR; op usuario de firenet/vendedores),
//             para o padrao dos campos de vendedor, como o DM.UsuarioVendedor do Firenet.
import { useContext, useEffect, useState } from 'react';

import Api from '../Api';
import { AuthContext } from '../Contextos/Auth';

// Busca o vendedor do usuario logado ao montar a tela.
// aplicar(vendedor): chamado uma vez quando o usuario e vendedor ({ VEN_CODIGO, VEN_NOME }), para preencher os campos.
// Devolve { vendedor }: null enquanto carrega ou se o usuario nao for vendedor ativo na empresa.
export const useVendedorUsuario = (aplicar) => {
    const { empresaSelecionada } = useContext(AuthContext);
    const [ vendedor, setVendedor ] = useState(null);

    useEffect(() => {
        if (!empresaSelecionada?.value) return;
        let ativo = true;
        const formData = new FormData();
        formData.set('op', 'usuario');
        formData.set('empresa', empresaSelecionada.value);
        Api.post('firenet/vendedores', formData)
            .then((response) => {
                if (!ativo || response.data.erro === 'S') return;
                const dados = response.data.msg;
                if (!dados || !(Number(dados.VEN_CODIGO) > 0)) return;
                const v = { VEN_CODIGO: dados.VEN_CODIGO, VEN_NOME: dados.VEN_NOME };
                setVendedor(v);
                if (aplicar) aplicar(v);
            })
            .catch(() => {}); // sem o vendedor do usuario, os campos ficam como estao.
        return () => { ativo = false; };
        //eslint-disable-next-line
    },[empresaSelecionada?.value]);

    return { vendedor };
};
