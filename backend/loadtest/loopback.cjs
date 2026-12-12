const net = require('node:net');
const listen = net.Server.prototype.listen;
net.Server.prototype.listen = function (port, host, ...args) {
  if (port !== 3100 || host !== '0.0.0.0') throw new Error('Expected isolated benchmark listener');
  return listen.call(this, port, '127.0.0.1', ...args);
};
