
# Wait for a join command that points to THIS cluster's control plane
# (protects against a stale value left from a previous control plane)
until JOIN_CMD=$(aws ssm get-parameter \
      --name "${join_param_name}" \
      --with-decryption \
      --query Parameter.Value \
      --output text \
      --region ${region} 2>/dev/null) \
    && [[ "$${JOIN_CMD}" == "kubeadm join ${control_plane_ip}:6443"* ]]; do
  echo "Waiting for join command from ${control_plane_ip} in SSM..."
  sleep 15
done

eval "$${JOIN_CMD}"
